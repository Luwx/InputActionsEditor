// Sequential calls on the same receiver read more clearly than cascades here.
// ignore_for_file: cascade_invocations

import 'package:collection/collection.dart';
import 'package:edit_tree/edit_tree.dart';
import 'package:meta/meta.dart';
import 'package:test/test.dart';

@immutable
class Folder {
  const Folder(this.name, {this.folders = const [], this.id});

  final String name;
  final List<Folder> folders;
  final int? id;

  Folder copy({String? name, List<Folder>? folders, int? id}) =>
      Folder(name ?? this.name, folders: folders ?? this.folders, id: id);

  @override
  bool operator ==(Object other) =>
      other is Folder &&
      other.name == name &&
      other.id == id &&
      const ListEquality<Folder>().equals(other.folders, folders);

  @override
  int get hashCode => Object.hash(name, id, Object.hashAll(folders));
}

class FolderNode extends EditNode<Folder> {
  FolderNode(super.tree, super.initial);

  late final ChildList<Folder, Folder, FolderNode> folders = ChildList(
    this,
    read: (folder) => folder.folders,
    write: (folder, folders) => folder.copy(folders: folders, id: folder.id),
    idOf: (folder) => folder.id,
    create: (folder) => FolderNode(tree, folder),
  );

  @override
  List<ChildList<Folder, Folder, FolderNode>> get childLists => [folders];

  @override
  int? idOf(Folder snapshot) => snapshot.id;

  @override
  Folder withId(Folder snapshot, int? id) => snapshot.copy(id: id);

  void rename(String name) => data.update((folder) => folder.copy(name: name));
}

/// Names never keep surrounding spaces; folder 1 undoes apart.
class Drive extends EditTree {
  Drive(Folder snapshot) {
    root = FolderNode(this, snapshot);
    silently(root.commit);
  }

  @override
  late final FolderNode root;

  @override
  Object? scopeOf(Change change) =>
      change is ValueChange && change.owner.id == 1 ? 'first' : null;

  @override
  void normalize() {
    void trim(FolderNode folder) {
      folder.data.update((f) => f.copy(name: f.name.trim()));
      folder.folders.items.forEach(trim);
    }

    trim(root);
  }

  FolderNode folder(int id) => node<FolderNode>(id)!;
}

const _initialFolders = Folder(
  'root',
  folders: [
    Folder('a', id: 1, folders: [Folder('a1', id: 11)]),
    Folder('b', id: 2),
  ],
);

List<String> _names(Folder folder) => [
  for (final child in folder.folders) child.name,
];

void main() {
  test('children claim snapshot IDs before their parent', () {
    final drive = Drive(
      const Folder('root', id: 17, folders: [Folder('child', id: 17)]),
    );

    expect(drive.root.id, isNot(17));
    expect(drive.folder(17).draft.name, 'child');
  });

  test(
    'draft snapshots share unchanged subtrees',
    () {
      final drive = Drive(_initialFolders);
      final before = drive.root.draft;

      drive.folder(11).rename('renamed');

      final after = drive.root.draft;
      expect(after.folders[0].folders.single.name, 'renamed');
      expect(identical(after.folders[1], before.folders[1]), isTrue);
      expect(after.folders[0].id, 1);
    },
  );

  test('an edit is one undo step, and normalize joins it', () {
    final drive = Drive(_initialFolders);
    var changes = 0;
    drive.onChange = () => changes++;

    drive.edit(() => drive.folder(2).rename('  c  '));
    expect(drive.folder(2).draft.name, 'c');

    drive.undo();
    expect(drive.folder(2).draft.name, 'b');
    drive.redo();
    expect(drive.folder(2).draft.name, 'c');
    expect(changes, 3);
  });

  test('steps with one coalesce key fold while they come quickly', () {
    final drive = Drive(_initialFolders);
    var now = DateTime(2020);
    drive.history.clock = () => now;

    for (final name in ['x', 'xy', 'xyz']) {
      drive.edit(() => drive.folder(2).rename(name), coalesce: 2);
      now = now.add(const Duration(milliseconds: 100));
    }
    now = now.add(const Duration(seconds: 1));
    drive.edit(() => drive.folder(2).rename('later'), coalesce: 2);

    drive.undo();
    expect(drive.folder(2).draft.name, 'xyz');
    drive.undo();
    expect(drive.folder(2).draft.name, 'b');
    expect(drive.history.canUndo(), isFalse);
  });

  test('a scoped undo takes the newest step of its scope only', () {
    final drive = Drive(_initialFolders);
    drive.folder(1).rename('x');
    drive.folder(2).rename('y');

    drive.undo(scope: 'first');

    expect(drive.folder(1).draft.name, 'a');
    expect(drive.folder(2).draft.name, 'y');
    expect(drive.history.canUndo(scope: 'first'), isFalse);
  });

  group('baseline', () {
    test('dirty follows the baseline, clean again when undone back', () {
      final drive = Drive(_initialFolders);
      drive.folder(11).rename('x');

      expect(drive.folder(11).dirty, DirtyMarkState.changedFromSaved);
      expect(drive.folder(1).dirty, DirtyMarkState.changedFromSaved);
      expect(drive.folder(2).dirty, DirtyMarkState.clean);

      drive.undo();
      expect(drive.root.dirty, DirtyMarkState.clean);
    });

    test('an added entity is new until committed', () {
      final drive = Drive(_initialFolders);
      final added = FolderNode(drive, const Folder('c'));
      drive.root.folders.add(added);

      expect(added.dirty, DirtyMarkState.newUnsaved);
      drive.silently(drive.root.commit);
      expect(drive.root.dirty, DirtyMarkState.clean);
    });

    test('discard is silent, revert is an undo step', () {
      final drive = Drive(_initialFolders);
      drive.folder(2).rename('c');
      drive.silently(drive.root.discard);
      expect(drive.folder(2).draft.name, 'b');

      drive.folder(2).rename('d');
      drive.folder(2).revert();
      expect(drive.folder(2).draft.name, 'b');
      drive.undo();
      expect(drive.folder(2).draft.name, 'd');
    });

    test('an entity moved to another list keeps its baseline once saved', () {
      final drive = Drive(_initialFolders);
      final moved = drive.folder(11);
      moved.detach();
      drive.folder(2).folders.add(moved);

      drive.silently(drive.root.commit);

      expect(moved.dirty, DirtyMarkState.clean);
      expect(_names(drive.root.saved!.folders[1]), ['a1']);
    });

    test('an entity removed before a save comes back as new', () {
      final drive = Drive(_initialFolders);
      drive.edit(() => drive.folder(2).detach());
      drive.silently(drive.root.commit);

      drive.undo();

      expect(drive.folder(2).dirty, DirtyMarkState.newUnsaved);
    });

    test('a written snapshot becomes the baseline, later edits stay dirty', () {
      final drive = Drive(_initialFolders);
      drive.folder(2).rename('written');
      final written = drive.root.draft;
      drive.folder(2).rename('typed during the write');

      drive.silently(() => drive.root.takeBaseline(written));

      expect(drive.root.saved, written);
      expect(drive.folder(1).dirty, DirtyMarkState.clean);
      expect(drive.folder(2).dirty, DirtyMarkState.changedFromSaved);
    });
  });

  test('a list takes entities held under their base type', () {
    final drive = Drive(_initialFolders);
    final held = <EditNode<Object>>[FolderNode(drive, const Folder('c'))];

    drive.root.folders.insert(held, after: drive.folder(2));

    expect(_names(drive.root.draft), ['a', 'b', 'c']);
  });
}
