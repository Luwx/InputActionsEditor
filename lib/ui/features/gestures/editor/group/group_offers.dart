import 'package:input_actions_editor/model/gesture_entry.dart';
import 'package:input_actions_editor/model/mouse_gesture.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/trigger/sections/lock_pointer_field.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/trigger/sections/speed_field.dart';

bool offersSpeed(GestureGroup group) {
  if (group.speed != null) return true;
  final gestures = group.gestures;
  // A wheel trigger given a speed never fires: its events carry none.
  return gestures.any((g) => speedSetOn(g) != null) &&
      !gestures.any((g) => g is WheelGesture);
}

bool offersLockPointer(GestureGroup group) =>
    group.lockPointer != null ||
    group.gestures.any((g) => lockPointerSetOn(g) != null);

bool offersInstant(GestureGroup group) =>
    group.instant != null || group.gestures.any((g) => g is PressGesture);
