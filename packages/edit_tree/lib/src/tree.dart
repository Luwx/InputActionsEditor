import 'package:collection/collection.dart';
import 'package:edit_tree/src/dirty_mark_state.dart';
import 'package:edit_tree/src/history.dart';

int _idSequence = 0;

/// Process-wide, so an id held across a reload never names a new node.
int reserveNodeId() => ++_idSequence;

final class ValueChange<T> implements Change {
  ValueChange(this.target, this.before, this.after);

  final TrackedValue<T> target;
  final T before;
  final T after;

  EditNode<Object> get owner => target.owner;

  @override
  void undo() => target._write(before);

  @override
  void redo() => target._write(after);
}

final class ListChange<E extends EditNode<Object>> implements Change {
  ListChange(this.list, this.before, this.after);

  final NodeChildren<E> list;
  final List<E> before;
  final List<E> after;

  EditNode<Object> get parent => list.parent;

  @override
  void undo() => list._write(before);

  @override
  void redo() => list._write(after);
}

/// Owns the node registry and undo history for one draft.
abstract class EditTree {
  final History history = History();

  /// Runs after every recorded edit, undo, redo and [silently] block.
  void Function()? onChange;

  EditNode<Object> get root;

  final Map<int, EditNode<Object>> _nodes = {};
  List<Change>? _open;
  bool _silent = false;
  int _savedGeneration = 0;

  /// Finds a node by [id] while it is attached to the root.
  E? node<E extends EditNode<Object>>(int id) {
    final node = _registeredNode<E>(id);
    return node != null && node.attached ? node : null;
  }

  E? _registeredNode<E extends EditNode<Object>>(int id) {
    final node = _nodes[id];
    return node is E ? node : null;
  }

  /// The undo scope a step falls in, judged by its first change.
  Object? scopeOf(Change change) => null;

  /// Brings the tree back to its invariants at the end of an edit; whatever it
  /// writes joins that edit.
  void normalize() {}

  /// Records everything [body] writes as one undo step. Steps sharing a
  /// non-null [coalesce] key fold into one, see [History.push].
  void edit(void Function() body, {Object? coalesce}) {
    if (_open != null || _silent) {
      body();
      return;
    }
    final changes = _open = [];
    var key = coalesce;
    try {
      body();
      final made = changes.length;
      if (made > 0) normalize();
      if (changes.length > made) key = null;
    } catch (_) {
      for (final change in changes.reversed) {
        change.undo();
      }
      rethrow;
    } finally {
      _open = null;
    }
    if (changes.isEmpty) return;
    history.push(
      changes,
      scope: scopeOf(changes.first),
      coalesce: key,
    );
    onChange?.call();
  }

  /// Writes without recording, for loads, commits and discards.
  void silently(void Function() body) {
    final wasSilent = _silent;
    _silent = true;
    try {
      body();
    } finally {
      _silent = wasSilent;
      _savedGeneration++;
    }
    if (!wasSilent) onChange?.call();
  }

  /// Takes the newest step of [scope], of any scope when null.
  HistoryEntry? undo({Object? scope}) {
    final entry = history.popUndo(scope: scope);
    if (entry == null) return null;
    _replay(() {
      for (final change in entry.changes.reversed) {
        change.undo();
      }
    });
    return entry;
  }

  HistoryEntry? redo({Object? scope}) {
    final entry = history.popRedo(scope: scope);
    if (entry == null) return null;
    _replay(() {
      for (final change in entry.changes) {
        change.redo();
      }
    });
    return entry;
  }

  void _replay(void Function() body) {
    _silent = true;
    try {
      body();
    } finally {
      _silent = false;
    }
    onChange?.call();
  }

  void _apply(Change change) {
    if (_silent) {
      change.redo();
      return;
    }
    final open = _open;
    if (open == null) {
      edit(() => _apply(change));
      return;
    }
    open.add(change);
    change.redo();
  }

  int _register(EditNode<Object> node, int? id) {
    final claimed = id != null && !_nodes.containsKey(id)
        ? id
        : reserveNodeId();
    if (claimed > _idSequence) _idSequence = claimed;
    _nodes[claimed] = node;
    return claimed;
  }
}

/// A stable editing node that reconstructs draft and saved snapshots of [T]:
/// its own data in [data], each of its [childLists] holding child nodes.
abstract class EditNode<T extends Object> {
  /// Builds the children before claiming an id, so the ids they carry are
  /// claimed first.
  EditNode(this.tree, T initial) {
    for (final list in childLists) {
      list._fill(initial);
    }
    data = TrackedValue<T>(this, _strip(initial), equivalent: equivalent);
    id = tree._register(this, idOf(initial));
  }

  final EditTree tree;
  late final int id;

  /// The node's own data: the snapshot with its ID cleared and its child
  /// lists emptied.
  late final TrackedValue<T> data;
  NodeChildren<EditNode<Object>>? _list;

  /// Every child list, each declared once as a [ChildList] field.
  ChildLists<T> get childLists => const [];

  int? idOf(T snapshot) => null;

  T withId(T snapshot, int? id) => snapshot;

  /// When two values of the node's own data read the same.
  bool equivalent(T a, T b) => deepEquals(a, b);

  /// Whether the node has a saved baseline.
  bool get hasSaved => data.hasSaved;

  NodeChildren<EditNode<Object>>? get container => _list;

  EditNode<Object>? get parent => _list?.parent;

  bool get attached =>
      identical(this, tree.root) || (_list?.parent.attached ?? false);

  bool isWithin(EditNode<Object> ancestor) {
    for (var node = parent; node != null; node = node.parent) {
      if (identical(node, ancestor)) return true;
    }
    return false;
  }

  void detach() => _list?.remove(this);

  T? _draft;
  T? _saved;
  int _savedSnapshotGeneration = -1;
  DirtyMarkState? _dirty;
  int _dirtyGeneration = -1;

  /// The draft snapshot, cached until this node or a descendant changes.
  T get draft => _draft ??= _buildSnapshot(data.value, saved: false);

  /// The saved snapshot, or `null` before this node has a baseline.
  T? get saved {
    if (_savedSnapshotGeneration != tree._savedGeneration) {
      _saved = hasSaved ? _buildSnapshot(data.saved, saved: true) : null;
      _savedSnapshotGeneration = tree._savedGeneration;
    }
    return _saved;
  }

  T _strip(T snapshot) => withId(
    childLists.fold(snapshot, (snapshot, list) => list._strip(snapshot)),
    null,
  );

  T _buildSnapshot(T own, {required bool saved}) => withId(
    childLists.fold(own, (snapshot, list) => list._dress(snapshot, saved)),
    id,
  );

  /// Replaces local data while retaining the node's ID and existing children.
  void replace(T snapshot) => data.value = _strip(snapshot);

  /// Adopts [saved] in [EditTree.silently], preserving later draft edits.
  void takeBaseline(T saved, {bool own = true, bool children = true}) {
    if (own) data.adopt(_strip(saved));
    if (!children) return;
    final current = draft;
    for (final list in childLists) {
      list._forget();
    }
    for (final list in childLists) {
      list._adopt(current, saved);
    }
  }

  bool _adoptSnapshot(Object? snapshot) {
    if (snapshot is! T) return false;
    takeBaseline(snapshot);
    return true;
  }

  DirtyMarkState get dirty {
    final cached = _dirty;
    if (cached != null && _dirtyGeneration == tree._savedGeneration) {
      return cached;
    }
    _dirtyGeneration = tree._savedGeneration;
    return _dirty = _computeDirty();
  }

  DirtyMarkState _computeDirty() {
    if (!hasSaved) return DirtyMarkState.newUnsaved;
    final changed =
        data.dirty.isDirty ||
        childLists.any((list) => list.subtreeDirty.isDirty);
    return changed ? DirtyMarkState.changedFromSaved : DirtyMarkState.clean;
  }

  void _invalidate() {
    _draft = null;
    _dirty = null;
    parent?._invalidate();
  }

  /// Restores saved data and children through recorded edits.
  void revert() {
    data.revert();
    for (final list in childLists) {
      list.revert();
    }
  }

  /// Records the current subtree as saved inside [EditTree.silently].
  void commit() {
    data.commit();
    for (final list in childLists) {
      list.commit();
    }
  }

  /// Restores the saved subtree inside [EditTree.silently].
  void discard() {
    for (final list in childLists) {
      list.discard();
    }
    data.discard();
  }

  void _forget() {
    data._forget();
    for (final list in childLists) {
      list._forget();
    }
  }
}

/// An immutable value an [EditNode] owns, with its saved baseline.
class TrackedValue<T> {
  TrackedValue(this.owner, T value, {bool Function(T a, T b)? equivalent})
    : _value = value,
      _equivalent = equivalent;

  final EditNode<Object> owner;
  T _value;
  T? _saved;
  bool _hasSaved = false;
  final bool Function(T a, T b)? _equivalent;

  T get value => _value;

  set value(T next) {
    if (next == _value) return;
    owner.tree._apply(ValueChange<T>(this, _value, next));
  }

  void update(T Function(T value) transform) => value = transform(_value);

  bool get hasSaved => _hasSaved;

  T get saved {
    assert(_hasSaved, 'No saved value');
    return _saved as T;
  }

  bool equivalent(T a, T b) => _equivalent?.call(a, b) ?? deepEquals(a, b);

  DirtyMarkState get dirty {
    if (!_hasSaved) return DirtyMarkState.newUnsaved;
    return equivalent(_value, _saved as T)
        ? DirtyMarkState.clean
        : DirtyMarkState.changedFromSaved;
  }

  void revert() {
    if (_hasSaved) value = _saved as T;
  }

  /// Takes [saved] as the baseline without touching the value.
  void adopt(T saved) {
    _saved = saved;
    _hasSaved = true;
  }

  /// Baseline bookkeeping; call inside [EditTree.silently].
  void commit() => adopt(_value);

  /// Baseline bookkeeping; call inside [EditTree.silently].
  void discard() {
    if (_hasSaved) _write(_saved as T);
  }

  void _write(T next) {
    _value = next;
    owner._invalidate();
  }

  void _forget() {
    _saved = null;
    _hasSaved = false;
  }
}

/// One ordered collection of an [EditNode]'s children, with its saved order.
abstract class NodeChildren<E extends EditNode<Object>> {
  NodeChildren(this.parent, [Iterable<E> items = const []]) {
    _write(List.of(items));
  }

  final EditNode<Object> parent;
  List<E> _items = const [];
  List<E>? _saved;

  List<E> get items => UnmodifiableListView(_items);

  set items(List<E> next) {
    if (_sameItems(_items, next)) return;
    parent.tree._apply(ListChange<E>(this, _items, List.of(next)));
  }

  /// The baseline order, or null when the baseline has no such list.
  List<E>? get saved => switch (_saved) {
    final saved? => UnmodifiableListView(saved),
    null => null,
  };

  /// Takes the children as a caller holds them; each must be an [E].
  void insertAll(int index, Iterable<EditNode<Object>> children) =>
      items = [..._items]..insertAll(index, children.cast<E>());

  /// Right before [before] or after [after], both items of this list, or at
  /// the end.
  void insert(
    Iterable<EditNode<Object>> children, {
    EditNode<Object>? before,
    EditNode<Object>? after,
  }) {
    int indexOf(EditNode<Object> child) =>
        _items.indexWhere((e) => identical(e, child));
    final index = before != null
        ? indexOf(before)
        : after != null
        ? indexOf(after) + 1
        : _items.length;
    insertAll(index, children);
  }

  void add(E child) => insert([child]);

  void remove(E child) => items = [..._items]..remove(child);

  /// Takes [children] out of wherever they are and inserts them, see
  /// [insert]. Nothing moves when this list sits inside one of them, or when
  /// [before] is one of them.
  bool move(Iterable<EditNode<Object>> children, {EditNode<Object>? before}) {
    final moving = children.toList();
    final cycle = moving.any(
      (child) =>
          identical(child, before) ||
          identical(child, parent) ||
          parent.isWithin(child),
    );
    if (cycle) return false;
    for (final child in moving) {
      child.detach();
    }
    insert(moving, before: before);
    return true;
  }

  /// The item of this list that is [child] or holds it.
  E? holderOf(EditNode<Object> child) {
    for (EditNode<Object>? node = child; node != null; node = node.parent) {
      if (identical(node._list, this)) return node as E;
    }
    return null;
  }

  DirtyMarkState get dirty {
    final saved = _saved;
    if (saved == null) return DirtyMarkState.newUnsaved;
    return _sameItems(_items, saved)
        ? DirtyMarkState.clean
        : DirtyMarkState.changedFromSaved;
  }

  /// Membership, order, or any child against the baseline.
  DirtyMarkState get subtreeDirty {
    if (_saved == null) return DirtyMarkState.newUnsaved;
    return dirty.isDirty || _items.any((child) => child.dirty.isDirty)
        ? DirtyMarkState.changedFromSaved
        : DirtyMarkState.clean;
  }

  void revert() {
    final saved = _saved;
    if (saved == null) return;
    items = saved;
    for (final child in saved) {
      child.revert();
    }
  }

  /// Takes [saved] as the baseline order without touching the items.
  void adopt(List<E>? saved) => _saved = saved == null ? null : List.of(saved);

  /// Baseline bookkeeping; call inside [EditTree.silently].
  void commit() {
    for (final child in _saved ?? const <EditNode<Object>>[]) {
      // A child moved to another list keeps its baseline there.
      if (!child.attached) child._forget();
    }
    _saved = List.of(_items);
    for (final child in _items) {
      child.commit();
    }
  }

  /// Baseline bookkeeping; call inside [EditTree.silently].
  void discard() {
    final saved = _saved;
    if (saved == null) return;
    _write(List.of(saved));
    for (final child in saved) {
      child.discard();
    }
  }

  void _write(List<E> next) {
    final kept = next.toSet();
    for (final child in _items) {
      if (!kept.contains(child) && identical(child._list, this)) {
        child._list = null;
      }
    }
    for (final child in next) {
      child._list = this;
    }
    _items = next;
    parent._invalidate();
  }

  void _forget() {
    for (final child in _saved ?? const <Never>[]) {
      child._forget();
    }
    _saved = null;
  }

  static bool _sameItems(List<EditNode<Object>> a, List<EditNode<Object>> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }
}

typedef ChildLists<P extends Object> =
    List<ChildList<P, Object?, EditNode<Object>>>;

/// A child list of a node whose snapshot is [P]: where its entries of type [C]
/// sit in that snapshot, and how each becomes an [E].
class ChildList<P extends Object, C, E extends EditNode<Object>>
    extends NodeChildren<E> {
  ChildList(
    super.parent, {
    required this.read,
    required this.write,
    required this.idOf,
    required this.create,
    this.wrap,
    this.unwrap,
  });

  final List<C> Function(P snapshot) read;
  final P Function(P snapshot, List<C> entries) write;
  final int? Function(C entry) idOf;
  final E Function(C entry) create;

  /// The entry for a child's snapshot, when the two types differ.
  final C Function(Object snapshot)? wrap;

  /// The child's snapshot for an entry, when the two types differ.
  final Object Function(C entry)? unwrap;

  void _fill(P snapshot) =>
      _write([for (final entry in read(snapshot)) create(entry)]);

  P _strip(P snapshot) => write(snapshot, <C>[]);

  P _dress(P snapshot, bool saved) => write(snapshot, [
    for (final child in saved ? _saved ?? const <Never>[] : _items)
      _entry(saved ? child.saved! : child.draft),
  ]);

  C _entry(Object snapshot) => switch (wrap) {
    final wrap? => wrap(snapshot),
    null => snapshot as C,
  };

  /// Matches the entries of [written] to children by id, inside
  /// [EditTree.silently]. A list [written] shares with [current] is simply
  /// committed.
  void _adopt(P current, P written) {
    final entries = read(written);
    if (identical(entries, read(current))) {
      commit();
      return;
    }
    E adopted(C entry) {
      final id = idOf(entry);
      final existing = id == null ? null : parent.tree._registeredNode<E>(id);
      final snapshot = unwrap?.call(entry) ?? entry;
      if (existing != null && existing._adoptSnapshot(snapshot)) {
        return existing;
      }
      return create(entry)..commit();
    }

    adopt([for (final entry in entries) adopted(entry)]);
  }
}
