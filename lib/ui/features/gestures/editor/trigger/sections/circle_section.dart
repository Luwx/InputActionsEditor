import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/state/edit_location_scope.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/trigger/sections/rotation_direction_select.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/widgets/revealed_field.dart';
import 'package:input_actions_editor/ui/l10n/context_ext.dart';

class CircleSection extends ConsumerWidget {
  const CircleSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final directionField = ref.gestureField(
      context,
      rotationDirectionField,
      fallback: () => RotationDirection.any,
    );
    return RevealedField(
      field: rotationDirectionField,
      child: RotationDirectionSelect(
        direction: directionField.value,
        onDirectionChanged: directionField.onChanged,
        label: l10n.sectionCircleDirectionLabel,
        tooltip: l10n.sectionCircleDirectionTooltip,
      ),
    );
  }
}
