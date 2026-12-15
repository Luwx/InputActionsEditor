import 'package:edit_tree/edit_tree.dart';
import 'package:input_actions_editor/domain/edit/edit_scope.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/domain/inheritance/group_inheritance.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/gesture.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';

/// The config being edited, against the baseline last read from or written
/// to disk.
final class ConfigTree extends EditTree {
  ConfigTree(Config draft, {Config? saved}) {
    root = ConfigRoot(this, draft);
    if (saved == null) return;
    silently(() {
      if (identical(saved, draft) || saved == draft) {
        root.commit();
      } else {
        root.takeBaseline(saved);
      }
    });
  }

  @override
  late final ConfigRoot root;

  @override
  EditScope scopeOf(Change change) =>
      change is ValueChange && identical(change.target, root.settings)
      ? const SettingsScope()
      : const GesturesScope();

  @override
  void normalize() {
    for (final tree in root.trees) {
      clearHandedValues(tree.items);
    }
  }

  GestureNode? gesture(GestureLocation location) =>
      node<GestureNode>(location.editId);

  GroupNode? group(GestureGroupLocation location) =>
      node<GroupNode>(location.editId);

  ActionNode? action(ActionLocation location) =>
      node<ActionNode>(location.editId);

  MenuItemNode? menuItem(MenuItemLocation location) =>
      node<MenuItemNode>(location.itemId);

  NodeChildren<ActionNode>? actions(ActionSource source) => switch (source) {
    GestureActions(:final parentId) => node<GestureNode>(parentId)?.actions,
    MenuItemActions(:final parentId) => switch (node<MenuItemNode>(parentId)) {
      final item? when item.data.value is ActionMenuItem => item.actions,
      _ => null,
    },
  };

  /// The root of [device]'s tree, or the children of the group [groupKey].
  NodeChildren<GestureTreeNode<Object>>? level(
    DeviceType device,
    int? groupKey,
  ) => groupKey == null
      ? root.treeOf(device)
      : node<GroupNode>(groupKey)?.children;

  Iterable<GestureNode> get gestures =>
      root.trees.expand((tree) => _gesturesIn(tree.items));
}

final class ConfigRoot extends EditNode<Config> {
  ConfigRoot(super.tree, super.initial);

  /// One gesture tree per device, in [DeviceType.values] order.
  late final List<GestureEntries<Config>> trees = [
    for (final device in DeviceType.values)
      GestureEntries(
        this,
        device,
        read: (config) => config.entriesForDevice(device),
        write: (config, entries) =>
            config.withEntriesForDevice(device, entries),
      ),
  ];

  @override
  List<GestureEntries<Config>> get childLists => trees;

  /// Everything but the gesture trees.
  TrackedValue<Config> get settings => data;

  NodeChildren<GestureTreeNode<Object>> treeOf(DeviceType device) =>
      trees[device.index];

  DirtyMarkState get gesturesDirty =>
      [for (final tree in trees) tree.subtreeDirty].combined;
}

sealed class GestureTreeNode<T extends Object> extends EditNode<T> {
  GestureTreeNode(super.tree, this.device, super.initial);

  final DeviceType device;
}

final class GestureNode extends GestureTreeNode<Gesture> {
  GestureNode(super.tree, super.device, super.initial);

  late final ActionList<Gesture> actions = ActionList(
    this,
    read: (gesture) => gesture.common.actions,
    write: (gesture, actions) =>
        gesture.withCommon(gesture.common.copyWith(actions: actions)),
  );

  @override
  List<ActionList<Gesture>> get childLists => [actions];

  @override
  int? idOf(Gesture snapshot) => snapshot.common.editId;

  @override
  Gesture withId(Gesture snapshot, int? id) =>
      snapshot.withCommon(snapshot.common.copyWith(editId: id));

  @override
  bool equivalent(Gesture a, Gesture b) =>
      normalizeGesture(a) == normalizeGesture(b);

  GestureLocation get location => GestureLocation(device: device, editId: id);
}

final class GroupNode extends GestureTreeNode<GestureGroup> {
  GroupNode(super.tree, super.device, super.initial);

  late final GestureEntries<GestureGroup> children = GestureEntries(
    this,
    device,
    read: (group) => group.children,
    write: (group, children) => group.copyWith(children: children),
  );

  @override
  List<GestureEntries<GestureGroup>> get childLists => [children];

  @override
  int? idOf(GestureGroup snapshot) => snapshot.editId;

  @override
  GestureGroup withId(GestureGroup snapshot, int? id) =>
      snapshot.copyWith(editId: id);

  @override
  bool equivalent(GestureGroup a, GestureGroup b) =>
      gestureGroupMouseButtonsField.normalize(a) ==
      gestureGroupMouseButtonsField.normalize(b);

  GestureGroupLocation get location =>
      GestureGroupLocation(device: device, editId: id);
}

final class ActionNode extends EditNode<TriggerAction> {
  ActionNode(super.tree, super.initial);

  /// An [ActionGroup]'s actions.
  late final ActionList<TriggerAction> children = ActionList(
    this,
    read: (action) => switch (action.action) {
      ActionGroup(:final actions) => actions,
      _ => const [],
    },
    write: (action, actions) => switch (action.action) {
      ActionGroup() => action.copyWith(action: ActionGroup(actions: actions)),
      _ => action,
    },
  );

  /// A [ContextMenuAction]'s items.
  late final MenuItemList<TriggerAction> items = MenuItemList(
    this,
    read: (action) => switch (action.action) {
      ContextMenuAction(:final items) => items,
      _ => const [],
    },
    write: (action, items) => switch (action.action) {
      ContextMenuAction() => action.copyWith(
        action: ContextMenuAction(items: items),
      ),
      _ => action,
    },
  );

  @override
  ChildLists<TriggerAction> get childLists => [
    children,
    items,
  ];

  @override
  int? idOf(TriggerAction snapshot) => snapshot.editId;

  @override
  TriggerAction withId(TriggerAction snapshot, int? id) =>
      snapshot.copyWith(editId: id);

  @override
  bool equivalent(TriggerAction a, TriggerAction b) =>
      normalizeAction(a) == normalizeAction(b);

  bool get isGroup => data.value.action is ActionGroup;

  GestureNode? get gesture {
    for (var node = parent; node != null; node = node.parent) {
      if (node is GestureNode) return node;
    }
    return null;
  }
}

final class MenuItemNode extends EditNode<MenuItem> {
  MenuItemNode(super.tree, super.initial);

  /// An [ActionMenuItem]'s actions.
  late final ActionList<MenuItem> actions = ActionList(
    this,
    read: (item) => switch (item) {
      ActionMenuItem(:final actions) => actions,
      _ => const [],
    },
    write: (item, actions) => switch (item) {
      final ActionMenuItem item => item.copyWith(actions: actions),
      _ => item,
    },
  );

  /// A [SubMenuItem]'s items.
  late final MenuItemList<MenuItem> items = MenuItemList(
    this,
    read: (item) => switch (item) {
      SubMenuItem(:final items) => items,
      _ => const [],
    },
    write: (item, items) => switch (item) {
      final SubMenuItem item => item.copyWith(items: items),
      _ => item,
    },
  );

  @override
  ChildLists<MenuItem> get childLists => [
    actions,
    items,
  ];

  @override
  int? idOf(MenuItem snapshot) => snapshot.editId;

  @override
  MenuItem withId(MenuItem snapshot, int? id) => snapshot.copyWith(editId: id);
}

/// The actions inside a snapshot of type [P].
final class ActionList<P extends Object>
    extends ChildList<P, TriggerAction, ActionNode> {
  ActionList(
    EditNode<P> super.parent, {
    required super.read,
    required super.write,
  }) : super(
         idOf: (action) => action.editId,
         create: (action) => ActionNode(parent.tree, action),
       );
}

/// The menu items inside a snapshot of type [P].
final class MenuItemList<P extends Object>
    extends ChildList<P, MenuItem, MenuItemNode> {
  MenuItemList(
    EditNode<P> super.parent, {
    required super.read,
    required super.write,
  }) : super(
         idOf: (item) => item.editId,
         create: (item) => MenuItemNode(parent.tree, item),
       );
}

/// A device's gesture tree inside a snapshot of type [P].
final class GestureEntries<P extends Object>
    extends ChildList<P, GestureEntry, GestureTreeNode<Object>> {
  GestureEntries(
    EditNode<P> super.parent,
    DeviceType device, {
    required super.read,
    required super.write,
  }) : super(
         idOf: (entry) => switch (entry) {
           SingleGesture(:final gesture) => gesture.common.editId,
           GestureGroup(:final editId) => editId,
         },
         create: (entry) => switch (entry) {
           SingleGesture(:final gesture) => GestureNode(
             parent.tree,
             device,
             gesture,
           ),
           final GestureGroup group => GroupNode(parent.tree, device, group),
         },
         wrap: (snapshot) => switch (snapshot) {
           final Gesture gesture => GestureEntry.single(gesture),
           _ => snapshot as GestureGroup,
         },
         unwrap: (entry) => switch (entry) {
           SingleGesture(:final gesture) => gesture,
           GestureGroup() => entry,
         },
       );
}

Iterable<GestureNode> _gesturesIn(List<GestureTreeNode<Object>> level) sync* {
  for (final node in level) {
    switch (node) {
      case GestureNode():
        yield node;
      case GroupNode():
        yield* _gesturesIn(node.children.items);
    }
  }
}
