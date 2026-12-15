import 'package:collection/collection.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';

extension GroupEdits on ConfigTree {
  /// After the last group of its level.
  void addGroup(DeviceType device, GestureGroup group, {int? parentKey}) {
    final target = level(device, parentKey);
    if (target == null) return;
    final at = target.items.lastIndexWhere((node) => node is GroupNode) + 1;
    target.insertAll(at, [GroupNode(this, device, group)]);
  }

  /// Changes to the group's children are ignored; they are entities of their
  /// own.
  void updateGroup(
    GestureGroupLocation location,
    GestureGroup Function(GestureGroup group) transform,
  ) {
    final entity = group(location);
    entity?.replace(transform(entity.draft));
  }

  /// Directly before the node [beforeKey] wherever it sits, otherwise last
  /// under the group [newParentKey], otherwise last at the root.
  void moveGroup(
    GestureGroupLocation location, {
    int? beforeKey,
    int? newParentKey,
  }) {
    final moved = group(location);
    final before = beforeKey == null
        ? null
        : node<GestureTreeNode<Object>>(beforeKey);
    if (moved == null || (beforeKey != null && before == null)) return;
    (before?.container ?? level(location.device, newParentKey))?.move([
      moved,
    ], before: before);
  }

  /// The group's children take its place.
  void ungroup(GestureGroupLocation location) {
    final entity = group(location);
    entity?.container?.move(entity.children.items, before: entity);
    entity?.detach();
  }

  void deleteGroup(GestureGroupLocation location) => group(location)?.detach();

  /// Moves the gestures [moved] into the group [groupKey], the root when null,
  /// where the drop left them in [order]: the device's flat gesture order with
  /// the moved ones already in place.
  void moveGestures(
    DeviceType device,
    List<int> order,
    Set<int> moved,
    int? groupKey,
  ) {
    final target = level(device, groupKey);
    final entities = [
      for (final id in order)
        if (moved.contains(id)) ?node<GestureNode>(id),
    ];
    if (target == null || entities.length != moved.length) return;
    final next = order
        .skip(order.lastIndexWhere(moved.contains) + 1)
        .map(node<GestureNode>)
        .nonNulls
        .firstWhereOrNull((gesture) => !moved.contains(gesture.id));
    target.move(
      entities,
      before: next == null ? null : target.holderOf(next),
    );
  }
}
