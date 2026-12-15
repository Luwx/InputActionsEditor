import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/model/gesture.dart';
import 'package:input_actions_editor/model/mouse_gesture.dart';
import 'package:input_actions_editor/ui/common/label_with_tooltip.dart';
import 'package:input_actions_editor/ui/common/unsaved_marker.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/state/gesture_editor_notifier.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/tooltips/tooltip_widgets.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/widgets/inheritable_field.dart';
import 'package:input_actions_editor/ui/l10n/context_ext.dart';

/// Whether [gesture] locks the pointer, null when it cannot. The daemon
/// honours `lock_pointer` on the single-point motion triggers only: the wheel
/// parses it and then never reads it.
bool? lockPointerSetOn(Gesture? gesture) => switch (gesture) {
  StrokeGesture(:final motion) ||
  SwipeGesture(:final motion) ||
  CircleGesture(:final motion) => motion.lockPointer ?? false,
  _ => null,
};

class LockPointerField extends ConsumerWidget {
  const LockPointerField({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offered = ref.selectScopedGesture(context, lockPointerSetOn) != null;
    return InheritableField(
      field: offered ? gestureLockPointerField : null,
      groupField: gestureGroupLockPointerField,
      builder: (context, field) => FCheckbox(
        value: field.value,
        onChange: field.onChanged,
        label: UnsavedLabel(
          state: field.dirty,
          onRevert: field.onRevert,
          mixed: field.mixed,
          child: LabelWithTooltip(
            label: context.l10n.motionLockPointerLabel,
            tooltipContent: const TriggerLockPointerTooltip(),
          ),
        ),
      ),
    );
  }
}
