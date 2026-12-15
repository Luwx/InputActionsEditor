import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/touchpad_gesture.dart';
import 'package:input_actions_editor/ui/debug/print_build.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/state/edit_location_scope.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/state/gesture_editor_notifier.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/trigger/sections/circle_section.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/trigger/sections/info_section.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/trigger/sections/pinch_section.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/trigger/sections/rotation_direction_select.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/trigger/sections/stroke/strokes_field.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/trigger/sections/swipe/swipe_mode_selector.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/widgets/finger_count_field.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/widgets/gesture_editor_layout.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/widgets/revealed_field.dart';
import 'package:input_actions_editor/ui/helpers/editable_field.dart';
import 'package:input_actions_editor/ui/l10n/context_ext.dart';

class TouchpadGestureEditor extends StatelessWidget {
  const TouchpadGestureEditor({
    required this.location,
    super.key,
  });

  final GestureLocation location;

  @override
  Widget build(BuildContext context) {
    printBuild(4, 'touchpadGestureEditor build');
    return GestureEditorLayout(
      location: location,
      sections: const [
        FingerCountField(),
        _TouchpadTriggerSection(),
      ],
    );
  }
}

class _TouchpadTriggerSection extends ConsumerWidget {
  const _TouchpadTriggerSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = context.gestureLocation;
    final kind = ref.watch(
      gestureEditorProvider(location).select((s) {
        return switch (s.gesture) {
          TouchpadGesture(:final triggerType) => triggerType,
          _ => null,
        };
      }),
    );
    return switch (kind) {
      TouchpadTriggerType.swipe => Builder(
        builder: (context) {
          final modeField = ref.gestureField(
            context,
            gestureSwipeModeField,
          );
          return RevealedField(
            field: gestureSwipeModeField,
            child: SwipeModeSelector(
              mode: modeField.value,
              onModeChanged: (mode) => tagEdits(
                context,
                (gestureSwipeModeField, location),
                () => modeField.onChanged(mode),
              ),
            ),
          );
        },
      ),
      TouchpadTriggerType.pinch => Builder(
        builder: (context) {
          final directionField = ref.gestureField(
            context,
            pinchDirectionField,
          );
          return RevealedField(
            field: pinchDirectionField,
            child: PinchSection(
              direction: directionField.value,
              onDirectionChanged: directionField.onChanged,
            ),
          );
        },
      ),
      TouchpadTriggerType.rotate => Builder(
        builder: (context) {
          final directionField = ref.gestureField(
            context,
            rotationDirectionField,
          );
          return RevealedField(
            field: rotationDirectionField,
            child: RotationDirectionSelect(
              direction: directionField.value,
              onDirectionChanged: directionField.onChanged,
              label: context.l10n.sectionRotateDirectionLabel,
              tooltip: context.l10n.sectionRotateDirectionTooltip,
            ),
          );
        },
      ),
      TouchpadTriggerType.circle => const CircleSection(),
      TouchpadTriggerType.tap => const InfoSection(
        title: 'Tap',
        description:
            'Activates when the specified number of fingers tap the touchpad.',
      ),
      TouchpadTriggerType.click => const InfoSection(
        title: 'Click',
        description:
            'Activates when the specified number of fingers physically click '
            'the touchpad.',
      ),
      TouchpadTriggerType.hold => const InfoSection(
        title: 'Hold',
        description:
            'Activates while the specified number of fingers are held on the '
            'touchpad.',
      ),
      TouchpadTriggerType.stroke => Builder(
        builder: (context) {
          final strokesField = ref.gestureField(
            context,
            gestureStrokesField,
          );
          return RevealedField(
            field: gestureStrokesField,
            child: StrokesField(
              strokes: strokesField.value,
              onStrokesChanged: strokesField.onChanged,
              deviceType: DeviceType.touchpad,
            ),
          );
        },
      ),
      null => const SizedBox.shrink(),
    };
  }
}
