# Editing tree

An `EditTree` tracks changes to a tree of values. The editor declares its nodes and child lists in
[config_tree.dart](../../lib/domain/edit/config_tree.dart).

| Type | Role |
| --- | --- |
| `EditTree` | Finds attached nodes by ID and records edits, undo, and redo. |
| `EditNode<T>` | Owns local data and child lists. Rebuilds immutable draft and saved snapshots of type `T`. |
| `TrackedValue<T>` | Stores a local value and its saved baseline. |
| `NodeChildren<N>` | Stores the current and saved order of one parent's child collection. |
| `ChildList<P, C, N>` | A `NodeChildren` that also knows where its entries sit in the parent snapshot. |
| `Field<V, T>` | Reads and writes a property, with optional defaults and text conversion. |

## Snapshots and local data

A node declares each child collection once, as a `late final` `ChildList`
field: `read` finds the entries in the parent snapshot, `write` puts them
back, `idOf` names an entry's node, and `create` builds a node for an entry.
The node lists those fields in `childLists`.

```dart
class FolderNode extends EditNode<Folder> {
  FolderNode(super.tree, super.initial);

  late final ChildList<Folder, Folder, FolderNode> folders = ChildList(
    this,
    read: (folder) => folder.folders,
    write: (folder, folders) => folder.copy(folders: folders),
    idOf: (folder) => folder.id,
    create: (folder) => FolderNode(tree, folder),
  );

  @override
  List<ChildList<Folder, Folder, FolderNode>> get childLists => [folders];

  @override
  int? idOf(Folder snapshot) => snapshot.id;

  @override
  Folder withId(Folder snapshot, int? id) => snapshot.copy(id: id);
}
```

The `EditNode` constructor does the rest from those declarations: it builds
the children from the initial snapshot, stores the snapshot without its
children as local data, and then claims the node's ID. `draft` and `saved`
write the current or saved children back through each list, and
`takeBaseline` matches the entries of a written snapshot to existing children
by ID.

Mixed collections convert list entries explicitly with `wrap` and `unwrap`.
A device list stores a single gesture inside `GestureEntry.single`, while its
live node works with a `Gesture` directly.

`data.value` holds the node's local data with its ID cleared and its child
lists emptied. `replace` updates that local data and retains the node's ID and
children. `draft` restores the ID and current lists, and `saved` does the
same using the saved values and order. A draft edit invalidates the snapshot
of the changed node and its ancestors. Compare snapshots or dirty state
across revisions because live nodes keep their identity through edits.

## Undo and IDs

Group related writes in `tree.edit` to give them one undo step and one change
notification. Writes during normalization join the same step. An exception
in the edit body or normalization rolls back the recorded writes. A write
outside `edit` opens its own step.

`scopeOf` uses the first recorded change to classify the step. Consecutive
steps with the same scope and coalescing key can fold within the history
window. Normalization that records additional writes prevents coalescing.

A node keeps the ID its snapshot carries (`idOf`) unless another node of the
tree holds it. New IDs come from a process-wide sequence, including when a
copy carries IDs already used in the tree. The IDs let the tree look up
attached nodes and match saved snapshots to existing nodes after moves and
removals. `withId` writes the assigned ID into snapshots and clears it from
local data. Nodes such as the config root override neither and still have a
live ID. Config snapshots carry these IDs in memory as `editId`.

## Saved baseline

Run `commit`, `discard`, and `takeBaseline` inside `tree.silently` so the
saved caches refresh without adding an undo step.

| Operation | Effect |
| --- | --- |
| `commit()` | Uses the current values and order as the saved baseline. |
| `discard()` | Restores the saved values and order. |
| `revert()` | Restores the saved values and order through recorded edits. |
| `takeBaseline(saved)` | Adopts a written snapshot while preserving later draft edits. |

`takeBaseline` matches children by ID, including children detached by an edit
made during a save. An unchanged list shared by the draft and written
snapshot can be committed directly. The `own` and `children` flags let
callers adopt only the part of the snapshot that was saved.

A node is `newUnsaved` until it has a baseline and `changedFromSaved` if its
local data, child order, membership, or descendants differ from that
baseline. Local data compares by deep equality unless the node overrides
`equivalent`.

When a list commits, a child moved to another list keeps its baseline. A
removed child that is still detached loses its baseline, so undoing that
removal after the save makes the child appear new.
