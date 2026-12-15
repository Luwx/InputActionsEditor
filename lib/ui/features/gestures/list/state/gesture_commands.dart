import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:input_actions_editor/domain/edit/edits/gesture_edits.dart';
import 'package:input_actions_editor/domain/edit/edits/group_edits.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/gesture.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';
import 'package:input_actions_editor/store/config_controller.dart';
import 'package:input_actions_editor/ui/features/gestures/list/state/gesture_clipboard.dart';

/// Stateless facade for the structural gesture/group operations the list view
/// triggers.
class GestureCommands {
  const GestureCommands(this._ref);

  final Ref _ref;

  ConfigController get _config => _ref.read(configControllerProvider.notifier);

  /// The added gesture's location, null when [groupKey] names no group.
  GestureLocation? addGesture(
    DeviceType device,
    Gesture gesture, {
    int? groupKey,
  }) {
    GestureLocation? added;
    _config.edit(
      (tree) => added = tree
          .addGesture(device, gesture, groupKey: groupKey)
          ?.location,
    );
    return added;
  }

  void duplicateGestures(Iterable<GestureLocation> gestures) => _config.edit(
    (tree) => tree.duplicateGestures(gestures),
  );

  void insertGestures(
    DeviceType device,
    List<Gesture> gestures, {
    GestureLocation? after,
    int? groupKey,
  }) => _config.edit(
    (tree) =>
        tree.insertGestures(device, gestures, after: after, groupKey: groupKey),
  );

  /// False when the clipboard holds no gestures for any of [devices].
  Future<bool> pasteGestures({
    required Iterable<DeviceType> devices,
    GestureLocation? after,
  }) async {
    var inserted = false;
    for (final device in devices) {
      final gestures = await GestureClipboard.read(device);
      if (gestures.isEmpty) continue;
      insertGestures(
        device,
        gestures,
        after: after?.device == device ? after : null,
      );
      inserted = true;
    }
    return inserted;
  }

  void renameGesture(GestureLocation location, String name) => _config.edit(
    (tree) => tree.updateCommon(
      location,
      (common) => common.copyWith(name: name.isEmpty ? null : name),
    ),
  );

  void removeGestures(Iterable<GestureLocation> gestures) =>
      _config.edit((tree) => tree.removeGestures(gestures));

  void setGesturesEnabled(
    Iterable<GestureLocation> gestures, {
    required bool enabled,
  }) => _config.edit(
    (tree) => tree.setGesturesEnabled(gestures, enabled: enabled),
  );

  void addGroup(DeviceType device, GestureGroup group, {int? parentKey}) =>
      _config.edit(
        (tree) => tree.addGroup(device, group, parentKey: parentKey),
      );

  void updateGroup(
    GestureGroupLocation location,
    GestureGroup Function(GestureGroup) update,
  ) => _config.edit(
    (tree) => tree.updateGroup(location, update),
  );

  void removeGroupAndUngroup(GestureGroupLocation location) =>
      _config.edit((tree) => tree.ungroup(location));

  void deleteGroupWithGestures(GestureGroupLocation location) =>
      _config.edit((tree) => tree.deleteGroup(location));

  void moveGroup(
    GestureGroupLocation location, {
    int? beforeKey,
    int? newParentKey,
  }) => _config.edit(
    (tree) => tree.moveGroup(
      location,
      beforeKey: beforeKey,
      newParentKey: newParentKey,
    ),
  );

  void moveGestures(
    DeviceType device,
    List<GestureLocation> order,
    Set<GestureLocation> moved,
    int? groupKey,
  ) => _config.edit(
    (tree) => tree.moveGestures(
      device,
      [for (final location in order) location.editId],
      {for (final location in moved) location.editId},
      groupKey,
    ),
  );
}

final gestureCommandsProvider = Provider<GestureCommands>(GestureCommands.new);
