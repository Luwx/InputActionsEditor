import 'package:edit_tree/edit_tree.dart';
import 'package:flutter/foundation.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';

/// A place an undone or redone change can be shown at.
@immutable
class EditReveal {
  const EditReveal({
    required this.changes,
    this.ticket = 0,
    this.moved = const {},
    this.gesture,
    this.group,
    this.actionEditId,
  }) : assert(
         (gesture == null) != (group == null),
         'An EditReveal points at one gesture or one group.',
       );

  final GestureLocation? gesture;

  /// Set instead of [gesture] when the step changed a group's own properties,
  /// which are edited in the group settings pane rather than in the list.
  final GestureGroupLocation? group;
  final int? actionEditId;

  /// Each touched node's data before and after the step, by node id.
  final Map<int, (Object?, Object?)> changes;

  /// Entities the step took out of one place and put in another.
  final Set<int> moved;

  /// Rises on every reveal, so repeating one still notifies listeners.
  final int ticket;

  EditReveal withTicket(int ticket) => EditReveal(
    gesture: gesture,
    group: group,
    actionEditId: actionEditId,
    changes: changes,
    moved: moved,
    ticket: ticket,
  );

  bool touched(int id) => changes.containsKey(id);

  /// Whether [field] is all the step changed on the node [id].
  bool changedOnly(int id, Field<Object?, Object?> field) {
    final change = changes[id];
    if (change == null) return false;
    final (before, after) = change;
    return field.canRead(before) &&
        field.canRead(after) &&
        deepEquals(
          field.normalize(field.write(before, field.read(after))),
          field.normalize(after),
        );
  }

  /// Whether the step changed any of [fields] on the node [id].
  bool changed(int id, Iterable<Field<Object?, Object?>> fields) {
    final change = changes[id];
    if (change == null) return false;
    final (before, after) = change;
    return fields.any((field) => field.changedBetween(before, after));
  }
}

/// What [entry] leaves to point at once [undone] or redone; null when it only
/// removed things or touched the settings.
EditReveal? revealOf(HistoryEntry entry, {required bool undone}) {
  final changes = <int, (Object?, Object?)>{};
  final ordered = undone ? entry.changes.reversed : entry.changes;
  for (final change in ordered) {
    if (change is! ValueChange) continue;
    final (before, after) = undone
        ? (change.after, change.before)
        : (change.before, change.after);
    final id = change.owner.id;
    changes[id] = (changes.containsKey(id) ? changes[id]!.$1 : before, after);
  }
  final removed = <EditNode<Object>>{};
  final added = <EditNode<Object>>{};
  for (final change in entry.changes) {
    if (change is! ListChange) continue;
    final (before, after) = undone
        ? (change.after, change.before)
        : (change.before, change.after);
    removed.addAll(before.where((node) => !after.contains(node)));
    added.addAll(after.where((node) => !before.contains(node)));
    if (before.length == after.length && before.toSet().containsAll(after)) {
      added.addAll(after);
      removed.addAll(after);
    }
  }
  final moved = {
    for (final node in added)
      if (removed.contains(node)) node.id,
  };
  for (final change in entry.changes) {
    final target = switch (change) {
      ValueChange() => change.owner,
      ListChange(:final parent, :final before, :final after) => _added(
        undone ? after : before,
        undone ? before : after,
        parent,
      ),
      _ => null,
    };
    if (target == null || !target.attached) continue;
    final reveal = _revealAt(target, changes, moved);
    if (reveal != null) return reveal;
  }
  return null;
}

EditNode<Object>? _added(
  List<EditNode<Object>> before,
  List<EditNode<Object>> after,
  EditNode<Object> parent,
) {
  final added = after.where((node) => !before.contains(node)).firstOrNull;
  if (added is GroupNode) return _firstGesture(added) ?? added;
  return added ?? (parent is ConfigRoot || parent is GroupNode ? null : parent);
}

GestureNode? _firstGesture(GroupNode group) {
  for (final node in group.children.items) {
    switch (node) {
      case GestureNode():
        return node;
      case GroupNode():
        if (_firstGesture(node) case final gesture?) return gesture;
    }
  }
  return null;
}

EditReveal? _revealAt(
  EditNode<Object> target,
  Map<int, (Object?, Object?)> changes,
  Set<int> moved,
) {
  EditReveal at({
    GestureLocation? gesture,
    GestureGroupLocation? group,
    int? action,
  }) => EditReveal(
    gesture: gesture,
    group: group,
    actionEditId: action,
    changes: changes,
    moved: moved,
  );

  return switch (target) {
    GestureNode() => at(gesture: target.location),
    GroupNode() => at(group: target.location),
    ActionNode(:final gesture?) => at(
      gesture: gesture.location,
      action: target.id,
    ),
    MenuItemNode(:final parent?) => _revealAt(parent, changes, moved),
    _ => null,
  };
}
