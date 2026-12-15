import 'package:collection/collection.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/gesture.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';

Gesture? gestureAt(Config? config, GestureLocation location) => config
    ?.gesturesForDevice(location.device)
    .firstWhereOrNull((gesture) => gesture.common.editId == location.editId);

GestureLocation? gestureLocationAt(
  Config? config,
  DeviceType device,
  int index,
) {
  final gestures = config?.gesturesForDevice(device) ?? const [];
  if (index < 0 || index >= gestures.length) return null;
  final editId = gestures[index].common.editId;
  return editId == null
      ? null
      : GestureLocation(device: device, editId: editId);
}

int? gestureIndexOf(Config? config, GestureLocation location) {
  final index =
      config
          ?.gesturesForDevice(location.device)
          .indexWhere((gesture) => gesture.common.editId == location.editId) ??
      -1;
  return index < 0 ? null : index;
}

GestureGroup? gestureGroupAt(
  Config? config,
  GestureGroupLocation location,
) {
  GestureGroup? find(List<GestureEntry> nodes) {
    for (final node in nodes) {
      if (node is! GestureGroup) continue;
      if (node.editId == location.editId) return node;
      if (find(node.children) case final found?) return found;
    }
    return null;
  }

  return config == null ? null : find(config.entriesForDevice(location.device));
}

/// Every action of [actions], nested ones after their parent, menu ones
/// included.
Iterable<TriggerAction> allActions(List<TriggerAction> actions) sync* {
  for (final action in actions) {
    yield action;
    switch (action.action) {
      case ActionGroup(:final actions):
        yield* allActions(actions);
      case ContextMenuAction(:final items):
        yield* _menuActions(items);
      default:
    }
  }
}

Iterable<TriggerAction> _menuActions(List<MenuItem> items) sync* {
  for (final item in items) {
    switch (item) {
      case ActionMenuItem(:final actions):
        yield* allActions(actions);
      case SubMenuItem(:final items):
        yield* _menuActions(items);
      default:
    }
  }
}
