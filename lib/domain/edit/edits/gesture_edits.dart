import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/gesture.dart';
import 'package:input_actions_editor/model/trigger_common.dart';

extension GestureEdits on ConfigTree {
  /// Null when [groupKey] names no group.
  GestureNode? addGesture(
    DeviceType device,
    Gesture gesture, {
    int? groupKey,
  }) {
    final target = level(device, groupKey);
    if (target == null) return null;
    final entity = GestureNode(this, device, gesture);
    target.add(entity);
    return entity;
  }

  /// Straight after [after] while it exists, otherwise at the end of the group
  /// [groupKey], otherwise at the end of the root.
  void insertGestures(
    DeviceType device,
    List<Gesture> gestures, {
    GestureLocation? after,
    int? groupKey,
  }) {
    final entities = [
      for (final gesture in gestures) GestureNode(this, device, gesture),
    ];
    final anchor = after == null ? null : gesture(after);
    (anchor?.container ?? level(device, groupKey))?.insert(
      entities,
      after: anchor,
    );
  }

  void removeGestures(Iterable<GestureLocation> locations) {
    for (final location in locations) {
      gesture(location)?.detach();
    }
  }

  void duplicateGestures(Iterable<GestureLocation> locations) {
    for (final location in locations) {
      final source = gesture(location);
      if (source == null) continue;
      final original = source.draft;
      final copy = original.withCommon(
        original.common.copyWith(name: '${original.common.name ?? ''}-copy'),
      );
      source.container!.insert([
        GestureNode(this, source.device, copy),
      ], after: source);
    }
  }

  void setGesturesEnabled(
    Iterable<GestureLocation> locations, {
    required bool enabled,
  }) {
    for (final location in locations) {
      updateCommon(
        location,
        (common) => common.copyWith(enabled: enabled ? null : false),
      );
    }
  }

  /// Changes to the gesture's actions are ignored; they are entities of their
  /// own.
  void updateGesture(
    GestureLocation location,
    Gesture Function(Gesture gesture) transform,
  ) {
    final entity = gesture(location);
    entity?.replace(transform(entity.draft));
  }

  void updateCommon(
    GestureLocation location,
    TriggerCommon Function(TriggerCommon common) transform,
  ) => updateGesture(
    location,
    (gesture) => gesture.withCommon(transform(gesture.common)),
  );
}
