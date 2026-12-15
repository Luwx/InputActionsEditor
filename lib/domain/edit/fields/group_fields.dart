import 'package:edit_tree/edit_tree.dart';
import 'package:input_actions_editor/model/condition.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/finger_range.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';

typedef GroupField<T> = Field<GestureGroup, T>;

GroupField<T> _group<T>(
  T? Function(GestureGroup group) get,
  GestureGroup Function(GestureGroup group, T value) set, {
  T? defaultValue,
  TextAdapter<T>? adapter,
}) => Field(
  get: get,
  set: set,
  defaultValue: defaultValue,
  adapter: adapter,
);

GroupField<bool> _flag(
  bool? Function(GestureGroup group) get,
  GestureGroup Function(GestureGroup group, bool? value) set, {
  required bool defaultValue,
}) => Field(
  get: get,
  set: set,
  clear: (group) => set(group, null),
  defaultValue: defaultValue,
);

final GroupField<Condition?> gestureGroupConditionsField = _group(
  (g) => g.conditions,
  (g, v) => g.copyWith(conditions: v),
);

final GroupField<String?> gestureGroupIdField = _group(
  (g) => g.id,
  (g, v) => g.copyWith(id: v),
  adapter: TextAdapter.nullableText(),
);

final GroupField<String?> gestureGroupThresholdField = _group(
  (g) => g.threshold,
  (g, v) => g.copyWith(threshold: v),
  adapter: TextAdapter.nullableText(),
);

final GroupField<int?> gestureGroupResumeTimeoutField = _group(
  (g) => g.resumeTimeout,
  (g, v) => g.copyWith(resumeTimeout: v),
  adapter: TextAdapter.nullableInt(),
);

final GroupField<bool> gestureGroupAcceleratedField = _flag(
  (g) => g.accelerated,
  (g, v) => g.copyWith(accelerated: v),
  defaultValue: false,
);

final GroupField<bool> gestureGroupBlockEventsField = _flag(
  (g) => g.blockEvents,
  (g, v) => g.copyWith(blockEvents: v),
  defaultValue: true,
);

final GroupField<bool> gestureGroupClearModifiersField = _flag(
  (g) => g.clearModifiers,
  (g, v) => g.copyWith(clearModifiers: v),
  defaultValue: false,
);

final GroupField<bool> gestureGroupSetLastTriggerField = _flag(
  (g) => g.setLastTrigger,
  (g, v) => g.copyWith(setLastTrigger: v),
  defaultValue: true,
);

final GroupField<Condition?> gestureGroupEndConditionsField = _group(
  (g) => g.endConditions,
  (g, v) => g.copyWith(endConditions: v),
);

final GroupField<List<MouseButtonValue>> gestureGroupMouseButtonsField = _group(
  (g) => g.mouseButtons,
  (g, v) => g.copyWith(mouseButtons: v),
  defaultValue: const [],
);

final GroupField<bool> gestureGroupMouseButtonsExactOrderField = _flag(
  (g) => g.mouseButtonsExactOrder,
  (g, v) => g.copyWith(mouseButtonsExactOrder: v),
  defaultValue: false,
);

final GroupField<FingerRange?> gestureGroupFingersField = _group(
  (g) => g.fingers,
  (g, v) => g.copyWith(fingers: v),
);

final GroupField<TriggerSpeed?> gestureGroupSpeedField = _group(
  (g) => g.speed,
  (g, v) => g.copyWith(speed: v),
);

final GroupField<bool> gestureGroupInstantField = _flag(
  (g) => g.instant,
  (g, v) => g.copyWith(instant: v),
  defaultValue: false,
);

final GroupField<bool> gestureGroupLockPointerField = _flag(
  (g) => g.lockPointer,
  (g, v) => g.copyWith(lockPointer: v),
  defaultValue: false,
);
