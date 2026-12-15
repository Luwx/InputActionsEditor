import 'package:collection/collection.dart';

/// A reversible step of an edit.
abstract interface class Change {
  void undo();

  void redo();
}

/// One undo step: what one edit, or one coalesced burst of edits, changed.
class HistoryEntry {
  HistoryEntry({
    required this.scope,
    required this.coalesceKey,
    required this.at,
  });

  final Object? scope;
  final Object? coalesceKey;
  DateTime at;
  final List<Change> changes = [];
}

/// Bounded undo and redo stacks of [HistoryEntry]s, each step in one scope.
class History {
  History({
    this.coalesceWindow = const Duration(milliseconds: 500),
    this.clock = DateTime.now,
    this.maxDepth = 200,
  });

  Duration coalesceWindow;
  DateTime Function() clock;
  final int maxDepth;

  final List<HistoryEntry> _undo = [];
  final List<HistoryEntry> _redo = [];

  bool canUndo({Object? scope}) => _indexOf(_undo, scope) != null;

  bool canRedo({Object? scope}) => _indexOf(_redo, scope) != null;

  /// Records [changes] as a new step, or folds them into the newest one when
  /// it carries the same non-null [coalesce] key and is recent enough.
  void push(
    List<Change> changes, {
    Object? scope,
    Object? coalesce,
  }) {
    final at = clock();
    final last = _undo.lastOrNull;
    _redo.clear();
    if (coalesce != null &&
        last != null &&
        last.coalesceKey == coalesce &&
        last.scope == scope &&
        at.difference(last.at) <= coalesceWindow) {
      last.changes.addAll(changes);
      last.at = at;
      return;
    }
    _undo.add(
      HistoryEntry(scope: scope, coalesceKey: coalesce, at: at)
        ..changes.addAll(changes),
    );
    if (_undo.length > maxDepth) _undo.removeAt(0);
  }

  /// Moves the newest step of [scope], of any scope when null, to the redo
  /// stack. The caller replays it.
  HistoryEntry? popUndo({Object? scope}) => _move(_undo, _redo, scope);

  HistoryEntry? popRedo({Object? scope}) => _move(_redo, _undo, scope);

  void forget(Object scope) {
    _undo.removeWhere((entry) => entry.scope == scope);
    _redo.removeWhere((entry) => entry.scope == scope);
  }

  void clear() {
    _undo.clear();
    _redo.clear();
  }

  static HistoryEntry? _move(
    List<HistoryEntry> from,
    List<HistoryEntry> to,
    Object? scope,
  ) {
    final index = _indexOf(from, scope);
    if (index == null) return null;
    final entry = from.removeAt(index);
    to.add(entry);
    return entry;
  }

  static int? _indexOf(List<HistoryEntry> entries, Object? scope) {
    if (scope == null) return entries.isEmpty ? null : entries.length - 1;
    final index = entries.lastIndexWhere((entry) => entry.scope == scope);
    return index < 0 ? null : index;
  }
}
