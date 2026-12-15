import 'package:edit_tree/edit_tree.dart';
import 'package:input_actions_editor/model/condition.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/finger_range.dart';
import 'package:input_actions_editor/model/gesture.dart';
import 'package:input_actions_editor/model/keyboard_gesture.dart';
import 'package:input_actions_editor/model/mouse_gesture.dart';
import 'package:input_actions_editor/model/stroke.dart';
import 'package:input_actions_editor/model/touchpad_gesture.dart';
import 'package:input_actions_editor/model/touchscreen_gesture.dart';
import 'package:input_actions_editor/model/trigger_common.dart';

typedef GestureField<T> = Field<Gesture, T>;

GestureField<T> _common<T>(
  T? Function(TriggerCommon common) get,
  TriggerCommon Function(TriggerCommon common, T value) set, {
  T? defaultValue,
  TextAdapter<T>? adapter,
}) => Field(
  get: (gesture) => get(gesture.common),
  set: (gesture, value) => gesture.withCommon(set(gesture.common, value)),
  defaultValue: defaultValue,
  adapter: adapter,
);

GestureField<T> _gestureCase<C extends Gesture, T>(
  T? Function(C gesture) get,
  C Function(C gesture, T value) set, {
  T? defaultValue,
}) => Field(
  get: (gesture) => get(gesture as C),
  set: (gesture, value) => set(gesture as C, value),
  test: (gesture) => gesture is C,
  defaultValue: defaultValue,
);

MotionCommon? motionOf(Gesture gesture) => switch (gesture) {
  MouseGesture(:final motion) => motion,
  TouchpadGesture() => gesture.motionOrNull,
  TouchscreenGesture() => gesture.motionOrNull,
  _ => null,
};

Gesture withMotion(Gesture gesture, MotionCommon motion) => switch (gesture) {
  MouseGesture() => gesture.withMotion(motion),
  TouchpadGesture() => gesture.withMotion(motion),
  TouchscreenGesture() => gesture.withMotion(motion),
  _ => gesture,
};

final GestureField<bool> gestureEnabledField = _common(
  (c) => c.enabled,
  (c, v) => c.copyWith(enabled: v),
  defaultValue: true,
);

final GestureField<String?> gestureIdField = _common(
  (c) => c.id,
  (c, v) => c.copyWith(id: v),
  adapter: TextAdapter.nullableText(),
);

final GestureField<List<MouseButtonValue>> gestureMouseButtonsField = _common(
  (c) => c.mouseButtons,
  (c, v) => c.copyWith(mouseButtons: v),
);

final GestureField<bool> gestureMouseButtonsExactOrderField = _common(
  (c) => c.mouseButtonsExactOrder,
  (c, v) => c.copyWith(mouseButtonsExactOrder: v),
);

final GestureField<Condition?> gestureConditionsField = _common(
  (c) => c.conditions,
  (c, v) => c.copyWith(conditions: v),
);

final GestureField<Condition?> gestureEndConditionsField = _common(
  (c) => c.endConditions,
  (c, v) => c.copyWith(endConditions: v),
);

final GestureField<bool> gestureBlockEventsField = _common(
  (c) => c.blockEvents,
  (c, v) => c.copyWith(blockEvents: v),
  defaultValue: true,
);

final GestureField<bool> gestureClearModifiersField = _common(
  (c) => c.clearModifiers,
  (c, v) => c.copyWith(clearModifiers: v),
  defaultValue: false,
);

final GestureField<int?> gestureResumeTimeoutField = _common(
  (c) => c.resumeTimeout,
  (c, v) => c.copyWith(resumeTimeout: v),
  adapter: TextAdapter.nullableInt(),
);

final GestureField<bool> gestureSetLastTriggerField = _common(
  (c) => c.setLastTrigger,
  (c, v) => c.copyWith(setLastTrigger: v),
  defaultValue: true,
);

final GestureField<String?> gestureThresholdField = _common(
  (c) => c.threshold,
  (c, v) => c.copyWith(threshold: v),
  adapter: TextAdapter.nullableText(),
);

final GestureField<bool> gestureAcceleratedField = _common(
  (c) => c.accelerated,
  (c, v) => c.copyWith(accelerated: v),
  defaultValue: false,
);

final gestureSpeedField = Field<Gesture, TriggerSpeed?>(
  get: (g) => motionOf(g)?.speed,
  set: (g, v) => withMotion(g, motionOf(g)!.copyWith(speed: v)),
  test: (g) => motionOf(g) != null,
);

final gestureLockPointerField = Field<Gesture, bool>(
  get: (g) => motionOf(g)?.lockPointer,
  set: (g, v) => withMotion(g, motionOf(g)!.copyWith(lockPointer: v)),
  test: (g) => g is MouseGesture,
  defaultValue: false,
);

final gestureFingersField = Field<Gesture, FingerRange?>(
  get: (g) => switch (g) {
    TouchpadGesture(:final fingers) => fingers,
    TouchscreenGesture(:final fingers) => fingers,
    _ => null,
  },
  set: (g, v) => switch (g) {
    TouchpadGesture() => g.withFingers(v),
    TouchscreenGesture() => g.withFingers(v),
    _ => g,
  },
  test: (g) => g is TouchpadGesture || g is TouchscreenGesture,
);

final GestureField<bool> pressInstantField = _gestureCase<PressGesture, bool>(
  (g) => g.instant,
  (g, v) => g.copyWith(instant: v),
  defaultValue: false,
);

final gestureSwipeModeField = Field<Gesture, SwipeMode>(
  get: (g) => switch (g) {
    SwipeGesture(:final mode) ||
    TouchpadSwipeGesture(:final mode) ||
    TouchscreenSwipeGesture(:final mode) => mode,
    _ => null,
  },
  set: (g, v) => switch (g) {
    SwipeGesture() => g.copyWith(mode: v),
    TouchpadSwipeGesture() => g.copyWith(mode: v),
    TouchscreenSwipeGesture() => g.copyWith(mode: v),
    _ => g,
  },
  test: (g) =>
      g is SwipeGesture ||
      g is TouchpadSwipeGesture ||
      g is TouchscreenSwipeGesture,
);

final gestureStrokesField = Field<Gesture, List<Stroke>>(
  get: (g) => switch (g) {
    StrokeGesture(:final strokes) ||
    TouchpadStrokeGesture(:final strokes) ||
    TouchscreenStrokeGesture(:final strokes) => strokes,
    _ => null,
  },
  set: (g, v) => switch (g) {
    StrokeGesture() => g.copyWith(strokes: v),
    TouchpadStrokeGesture() => g.copyWith(strokes: v),
    TouchscreenStrokeGesture() => g.copyWith(strokes: v),
    _ => g,
  },
  test: (g) =>
      g is StrokeGesture ||
      g is TouchpadStrokeGesture ||
      g is TouchscreenStrokeGesture,
);

final rotationDirectionField = Field<Gesture, RotationDirection>(
  get: (g) => switch (g) {
    CircleGesture(:final direction) ||
    TouchpadRotateGesture(:final direction) ||
    TouchpadCircleGesture(:final direction) ||
    TouchscreenRotateGesture(:final direction) ||
    TouchscreenCircleGesture(:final direction) => direction,
    _ => null,
  },
  set: (g, v) => switch (g) {
    CircleGesture() => g.copyWith(direction: v),
    TouchpadRotateGesture() => g.copyWith(direction: v),
    TouchpadCircleGesture() => g.copyWith(direction: v),
    TouchscreenRotateGesture() => g.copyWith(direction: v),
    TouchscreenCircleGesture() => g.copyWith(direction: v),
    _ => g,
  },
  test: (g) =>
      g is CircleGesture ||
      g is TouchpadRotateGesture ||
      g is TouchpadCircleGesture ||
      g is TouchscreenRotateGesture ||
      g is TouchscreenCircleGesture,
);

final pinchDirectionField = Field<Gesture, PinchDirection>(
  get: (g) => switch (g) {
    TouchpadPinchGesture(:final direction) ||
    TouchscreenPinchGesture(:final direction) => direction,
    _ => null,
  },
  set: (g, v) => switch (g) {
    TouchpadPinchGesture() => g.copyWith(direction: v),
    TouchscreenPinchGesture() => g.copyWith(direction: v),
    _ => g,
  },
  test: (g) => g is TouchpadPinchGesture || g is TouchscreenPinchGesture,
);

final GestureField<WheelDirection> wheelDirectionField =
    _gestureCase<WheelGesture, WheelDirection>(
      (g) => g.direction,
      (g, v) => g.copyWith(direction: v),
    );

final GestureField<List<String>> shortcutKeysField =
    _gestureCase<ShortcutGesture, List<String>>(
      (g) => g.keys,
      (g, v) => g.copyWith(keys: v),
    );

final List<GestureField<Object?>> _gestureDefaults = [
  gestureEnabledField,
  gestureBlockEventsField,
  gestureClearModifiersField,
  gestureSetLastTriggerField,
  gestureAcceleratedField,
  gestureLockPointerField,
  pressInstantField,
];

Gesture normalizeGesture(Gesture gesture) => _gestureDefaults.fold(
  gesture,
  (gesture, field) => field.normalize(gesture),
);
