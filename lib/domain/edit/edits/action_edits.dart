import 'package:edit_tree/edit_tree.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/enums.dart';

extension ActionEdits on ConfigTree {
  /// The group [parentKey]'s actions, or [source]'s root level.
  NodeChildren<ActionNode>? _level(ActionSource source, int? parentKey) {
    if (parentKey == null) return actions(source);
    final parent = node<ActionNode>(parentKey);
    return parent != null && parent.isGroup ? parent.children : null;
  }

  /// Null when [parentKey] names no group.
  ActionNode? addAction(
    ActionSource source,
    TriggerAction action, {
    int? parentKey,
  }) {
    final target = _level(source, parentKey);
    if (target == null) return null;
    final entity = ActionNode(this, action);
    target.add(entity);
    return entity;
  }

  /// Keys inside another key's subtree go with it.
  void removeActions(Iterable<int> keys) {
    for (final action in _outermost(keys)) {
      action.detach();
    }
  }

  void duplicateActions(Iterable<int> keys) {
    for (final action in _outermost(keys)) {
      action.container!.insert([
        ActionNode(this, action.draft),
      ], after: action);
    }
  }

  void setActionsEnabled(Iterable<int> keys, {required bool enabled}) {
    for (final key in keys) {
      node<ActionNode>(
        key,
      )?.data.update((action) => action.copyWith(enabled: enabled));
    }
  }

  /// After [afterKey] in their order, otherwise last in the group [parentKey],
  /// otherwise last at the root.
  void insertActions(
    ActionSource source,
    List<TriggerAction> actions, {
    int? afterKey,
    int? parentKey,
  }) {
    final entities = [for (final action in actions) ActionNode(this, action)];
    final anchor = afterKey == null ? null : node<ActionNode>(afterKey);
    (anchor?.container ?? _level(source, parentKey))?.insert(
      entities,
      after: anchor,
    );
  }

  /// Before [beforeKey], otherwise last in the group [newParentKey], otherwise
  /// last at the root. Any key that cannot move leaves everything in place.
  void moveActions(
    ActionSource source,
    List<int> keys, {
    int? beforeKey,
    int? newParentKey,
  }) {
    final moved = [for (final key in keys) node<ActionNode>(key)];
    final before = beforeKey == null ? null : node<ActionNode>(beforeKey);
    if (moved.contains(null) ||
        moved.toSet().length != moved.length ||
        (beforeKey != null && before == null)) {
      return;
    }
    (before?.container ?? _level(source, newParentKey))?.move(
      moved.nonNulls,
      before: before,
    );
  }

  void setActionTriggerOn(ActionLocation location, TriggerOn on) =>
      action(location)?.data.update(
        (action) => action.copyWith(
          on: on,
          interval: on.allowsInterval ? action.interval : null,
          threshold: on.allowsThreshold ? action.threshold : null,
        ),
      );

  List<ActionNode> _outermost(Iterable<int> keys) {
    final actions = [for (final key in keys) ?node<ActionNode>(key)];
    return [
      for (final action in actions)
        if (!actions.any(action.isWithin)) action,
    ];
  }
}
