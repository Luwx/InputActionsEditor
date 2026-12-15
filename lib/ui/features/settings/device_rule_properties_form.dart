import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/model/device_rule.dart';
import 'package:input_actions_editor/ui/features/settings/number_input_formatters.dart';
import 'package:input_actions_editor/ui/helpers/editable_field.dart';

/// A compact form for editing all device rule properties.
class DeviceRulePropertiesForm extends ConsumerWidget {
  const DeviceRulePropertiesForm({
    required this.properties,
    required this.onChanged,
    required this.colors,
    required this.typography,
    this.ruleIndex,
    super.key,
  });

  final DeviceRuleProperties properties;
  final void Function(DeviceRuleProperties) onChanged;
  final FColors colors;
  final FTypography typography;
  final int? ruleIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    EditableField<T>? field<T>(Field<DeviceRuleProperties, T> property) {
      final index = ruleIndex;
      return index == null
          ? null
          : ref.settingsField(deviceRuleProperty(index, property));
    }

    void Function(T value) write<T>(
      Field<DeviceRuleProperties, T> property,
      EditableField<T>? editable,
    ) =>
        editable?.onChanged ??
        (value) => onChanged(property.write(properties, value));

    Widget boolChip(String label, Field<DeviceRuleProperties, bool?> property) {
      final editable = field(property);
      return _BoolChip(
        label: label,
        value: editable?.value ?? property.read(properties),
        onChanged: write(property, editable),
        colors: colors,
        typography: typography,
      );
    }

    Widget numberChip(
      String label,
      Field<DeviceRuleProperties, double?> property,
    ) {
      final editable = field(property);
      return _NumberChip(
        label: label,
        value: editable?.value ?? property.read(properties),
        onChanged: write(property, editable),
        colors: colors,
        typography: typography,
      );
    }

    Widget intChip(String label, Field<DeviceRuleProperties, int?> property) {
      final editable = field(property);
      final onChanged = write(property, editable);
      return _NumberChip(
        label: label,
        value: (editable?.value ?? property.read(properties))?.toDouble(),
        isInt: true,
        onChanged: (v) => onChanged(v?.toInt()),
        colors: colors,
        typography: typography,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          'Properties',
          style: typography.body.sm.copyWith(fontWeight: FontWeight.w500),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            boolChip('ignore', ignoreProperty),
            boolChip('grab', grabProperty),
            intChip('motion_timeout', motionTimeoutProperty),
            numberChip('motion_threshold', motionThresholdProperty),
            intChip('press_timeout', pressTimeoutProperty),
            numberChip('swipe.angle_tolerance', swipeAngleToleranceProperty),
            boolChip(
              'unblock_buttons_on_timeout',
              unblockButtonsOnTimeoutProperty,
            ),
            boolChip('buttonpad', buttonpadProperty),
            intChip('click_timeout', clickTimeoutProperty),
            boolChip('handle_evdev_events', handleEvdevEventsProperty),
            numberChip('motion_threshold_2', motionThreshold2Property),
            numberChip('motion_threshold_3', motionThreshold3Property),
            intChip('pressure_ranges.finger', pressureRangesFingerProperty),
            intChip('pressure_ranges.thumb', pressureRangesThumbProperty),
            intChip('pressure_ranges.palm', pressureRangesPalmProperty),
          ],
        ),
        if (properties.isEmpty)
          Text(
            'No properties set. Add conditions'
            ' and properties to configure device behavior.',
            style: typography.body.xs.copyWith(color: colors.mutedForeground),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Chip widgets
// ---------------------------------------------------------------------------

class _BoolChip extends StatelessWidget {
  const _BoolChip({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.colors,
    required this.typography,
  });

  final String label;
  final bool? value;
  final void Function(bool?) onChanged;
  final FColors colors;
  final FTypography typography;

  @override
  Widget build(BuildContext context) {
    final isSet = value != null;
    return GestureDetector(
      onTap: () {
        if (!isSet) {
          onChanged(true);
        } else if (value == true) {
          onChanged(false);
        } else {
          onChanged(null);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSet ? colors.primary.withValues(alpha: 0.12) : colors.muted,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSet
                ? colors.primary.withValues(alpha: 0.4)
                : colors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Text(
              label,
              style: typography.body.xs.copyWith(
                fontFamily: 'monospace',
                color: isSet ? colors.primary : colors.mutedForeground,
              ),
            ),
            if (isSet)
              Text(
                ': ${value! ? 'true' : 'false'}',
                style: typography.body.xs.copyWith(
                  fontFamily: 'monospace',
                  color: colors.foreground,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NumberChip extends HookWidget {
  const _NumberChip({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.colors,
    required this.typography,
    this.isInt = false,
  });

  final String label;
  final double? value;
  final void Function(double?) onChanged;
  final FColors colors;
  final FTypography typography;
  final bool isInt;

  String _fmt(double? v) {
    if (v == null) return '';
    return isInt ? v.toInt().toString() : v.toString();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = useTextEditingController(text: _fmt(value));
    final focus = useFocusNode();
    final editing = useState(false);

    // Sync text when external value changes and not editing.
    final prevValue = usePrevious(value);
    if (prevValue != value && !editing.value) {
      ctrl.text = _fmt(value);
    }

    void set(double? next) {
      if (next != value) onChanged(next);
    }

    void emit(String text) {
      final trimmed = text.trim();
      if (trimmed.isEmpty) {
        set(null);
        return;
      }
      final parsed = double.tryParse(trimmed);
      if (parsed != null) set(parsed);
    }

    // Keep the "commit" logic in a ref so the focus listener stays fresh.
    final commitRef = useRef<void Function()>(() {})
      ..value = () {
        editing.value = false;
        emit(ctrl.text);
      };

    useEffect(() {
      void onFocusChange() {
        if (!focus.hasFocus && editing.value) commitRef.value();
      }

      focus.addListener(onFocusChange);
      return () => focus.removeListener(onFocusChange);
    }, const []);

    final isSet = value != null;

    if (editing.value) {
      return SizedBox(
        width: 140,
        child: Focus(
          focusNode: focus,
          child: FTextField(
            inputFormatters: [
              if (isInt) integerOnlyFormatter else decimalOnlyFormatter,
            ],
            control: FTextFieldControl.managed(
              controller: ctrl,
              onChange: (value) => emit(value.text),
            ),
            hint: label,
            onSubmit: (_) => commitRef.value(),
            autofocus: true,
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        ctrl.text = isSet ? _fmt(value) : '';
        editing.value = true;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => focus.requestFocus(),
        );
      },
      onSecondaryTap: isSet ? () => onChanged(null) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSet ? colors.primary.withValues(alpha: 0.12) : colors.muted,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSet
                ? colors.primary.withValues(alpha: 0.4)
                : colors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Text(
              label,
              style: typography.body.xs.copyWith(
                fontFamily: 'monospace',
                color: isSet ? colors.primary : colors.mutedForeground,
              ),
            ),
            if (isSet)
              Text(
                ': ${_fmt(value)}',
                style: typography.body.xs.copyWith(
                  fontFamily: 'monospace',
                  color: colors.foreground,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
