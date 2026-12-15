import 'package:edit_tree/edit_tree.dart';
import 'package:input_actions_editor/domain/conditions/condition_value_codec.dart';
import 'package:input_actions_editor/model/condition.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/device_rule.dart';
import 'package:input_actions_editor/model/effective_config_values.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/global_settings.dart';
import 'package:input_actions_editor/model/speed_settings.dart';

typedef SettingsField<T> = Field<Config, T>;

SettingsField<T> _global<T>(
  T? Function(GlobalSettings settings) get,
  GlobalSettings Function(GlobalSettings settings, T value) set, {
  T? defaultValue,
}) => Field(
  get: (c) => get(c.globalSettings),
  set: (c, v) => c.copyWith(globalSettings: set(c.globalSettings, v)),
  defaultValue: defaultValue,
);

final SettingsField<GlobalSettings> globalSettingsField = _global(
  (s) => s,
  (_, v) => v,
);

final SettingsField<bool> globalSettingsAutoreloadField = _global(
  (s) => s.autoreload,
  (s, v) => s.copyWith(autoreload: v),
  defaultValue: true,
);

final SettingsField<bool> globalSettingsExternalVariableAccessField = _global(
  (s) => s.externalVariableAccess,
  (s, v) => s.copyWith(externalVariableAccess: v),
  defaultValue: true,
);

final SettingsField<bool?> globalSettingsMouseStrokeOverlayEnabledField =
    _global(
      (s) => s.mouseStrokeOverlayEnabled,
      (s, v) => s.copyWith(mouseStrokeOverlayEnabled: v),
    );

final SettingsField<bool> globalSettingsNotificationsConfigErrorField = _global(
  (s) => s.notificationsConfigError,
  (s, v) => s.copyWith(notificationsConfigError: v),
  defaultValue: true,
);

final SettingsField<List<String>?> globalSettingsEmergencyCombinationField =
    _global(
      (s) => s.emergencyCombination,
      (s, v) => s.copyWith(emergencyCombination: v),
    );

SettingsField<SpeedSettings?> speedSettingsField(DeviceType device) => Field(
  get: (c) => c.speedForDevice(device),
  set: (c, v) => switch (device) {
    DeviceType.mouse => c.copyWith(mouseSpeed: v),
    DeviceType.touchpad => c.copyWith(touchpadSpeed: v),
    DeviceType.touchscreen => c.copyWith(touchscreenSpeed: v),
    DeviceType.keyboard || DeviceType.pointer => c,
  },
);

/// [field] of [device]'s speed settings; clearing the last value drops them.
SettingsField<T> speedField<T>(
  DeviceType device,
  Field<SpeedSettings, T> field,
) {
  final speed = speedSettingsField(device);
  return field.inside<Config>(
    (c) => speed.read(c) ?? const SpeedSettings(),
    (c, next) => speed.write(c, next.isEmpty ? null : next),
  );
}

Field<SpeedSettings, T> _speed<T>(
  T Function(SpeedSettings speed) get,
  SpeedSettings Function(SpeedSettings speed, T value) set,
) => Field(get: get, set: set);

final Field<SpeedSettings, int?> speedEvents = _speed(
  (s) => s.events,
  (s, v) => s.copyWith(events: v),
);

final Field<SpeedSettings, double?> speedSwipeThreshold = _speed(
  (s) => s.swipeThreshold,
  (s, v) => s.copyWith(swipeThreshold: v),
);

final Field<SpeedSettings, double?> speedPinchInThreshold = _speed(
  (s) => s.pinchInThreshold,
  (s, v) => s.copyWith(pinchInThreshold: v),
);

final Field<SpeedSettings, double?> speedPinchOutThreshold = _speed(
  (s) => s.pinchOutThreshold,
  (s, v) => s.copyWith(pinchOutThreshold: v),
);

final Field<SpeedSettings, double?> speedRotateThreshold = _speed(
  (s) => s.rotateThreshold,
  (s, v) => s.copyWith(rotateThreshold: v),
);

final deviceRulesField = Field<Config, List<DeviceRule>>(
  get: (c) => c.deviceRules,
  set: (c, v) => c.copyWith(deviceRules: v),
);

SettingsField<DeviceRule> deviceRuleField(int index) => Field(
  get: (c) => c.deviceRules[index],
  set: (c, v) => c.copyWith(deviceRules: [...c.deviceRules]..[index] = v),
  test: (c) => index < c.deviceRules.length,
);

SettingsField<Condition?> deviceRuleConditionsField(int index) {
  final rule = deviceRuleField(index);
  return Field<DeviceRule, Condition?>(
    get: (r) => r.conditions,
    set: (r, v) => r.copyWith(conditions: v),
  ).inside(
    rule.read,
    rule.write,
    test: rule.canRead,
  );
}

/// [property] of the device rule at [index].
SettingsField<T> deviceRuleProperty<T>(
  int index,
  Field<DeviceRuleProperties, T> property,
) {
  final rule = deviceRuleField(index);
  return property.inside<Config>(
    (c) => rule.read(c).properties,
    (c, next) => rule.write(c, rule.read(c).copyWith(properties: next)),
    test: rule.canRead,
  );
}

/// The properties of the rule the config holds for every [device]; written
/// into a new rule when there is none, the rule dropped once it is empty.
SettingsField<DeviceRuleProperties> defaultDevicePropertiesField(
  DeviceType device,
) => Field(
  get: (c) =>
      defaultDeviceRule(c, device)?.properties ?? const DeviceRuleProperties(),
  set: (c, v) => _setDefaultDeviceProperties(c, device, v),
);

SettingsField<T> defaultDeviceProperty<T>(
  DeviceType device,
  Field<DeviceRuleProperties, T> property,
) {
  final properties = defaultDevicePropertiesField(device);
  return property.inside<Config>(
    properties.read,
    properties.write,
  );
}

Field<DeviceRuleProperties, T> _property<T>(
  T Function(DeviceRuleProperties properties) get,
  DeviceRuleProperties Function(DeviceRuleProperties properties, T value) set, {
  TextAdapter<T>? adapter,
}) => Field(get: get, set: set, adapter: adapter);

final Field<DeviceRuleProperties, bool?> ignoreProperty = _property(
  (p) => p.ignore,
  (p, v) => p.copyWith(ignore: v),
);

final Field<DeviceRuleProperties, bool?> grabProperty = _property(
  (p) => p.grab,
  (p, v) => p.copyWith(grab: v),
);

final Field<DeviceRuleProperties, int?> motionTimeoutProperty = _property(
  (p) => p.motionTimeout,
  (p, v) => p.copyWith(motionTimeout: v),
  adapter: TextAdapter.nullableInt(),
);

final Field<DeviceRuleProperties, double?> motionThresholdProperty = _property(
  (p) => p.motionThreshold,
  (p, v) => p.copyWith(motionThreshold: v),
  adapter: TextAdapter.nullableDouble(),
);

final Field<DeviceRuleProperties, int?> pressTimeoutProperty = _property(
  (p) => p.pressTimeout,
  (p, v) => p.copyWith(pressTimeout: v),
  adapter: TextAdapter.nullableInt(),
);

final Field<DeviceRuleProperties, double?> swipeAngleToleranceProperty =
    _property(
      (p) => p.swipeAngleTolerance,
      (p, v) => p.copyWith(swipeAngleTolerance: v),
      adapter: TextAdapter.nullableDouble(),
    );

final Field<DeviceRuleProperties, bool?> unblockButtonsOnTimeoutProperty =
    _property(
      (p) => p.unblockButtonsOnTimeout,
      (p, v) => p.copyWith(unblockButtonsOnTimeout: v),
    );

final Field<DeviceRuleProperties, bool?> buttonpadProperty = _property(
  (p) => p.buttonpad,
  (p, v) => p.copyWith(buttonpad: v),
);

final Field<DeviceRuleProperties, int?> clickTimeoutProperty = _property(
  (p) => p.clickTimeout,
  (p, v) => p.copyWith(clickTimeout: v),
  adapter: TextAdapter.nullableInt(),
);

final Field<DeviceRuleProperties, bool?> handleEvdevEventsProperty = _property(
  (p) => p.handleEvdevEvents,
  (p, v) => p.copyWith(handleEvdevEvents: v),
);

final Field<DeviceRuleProperties, double?> motionThreshold2Property = _property(
  (p) => p.motionThreshold2,
  (p, v) => p.copyWith(motionThreshold2: v),
  adapter: TextAdapter.nullableDouble(),
);

final Field<DeviceRuleProperties, double?> motionThreshold3Property = _property(
  (p) => p.motionThreshold3,
  (p, v) => p.copyWith(motionThreshold3: v),
  adapter: TextAdapter.nullableDouble(),
);

final Field<DeviceRuleProperties, int?> pressureRangesFingerProperty =
    _property(
      (p) => p.pressureRangesFinger,
      (p, v) => p.copyWith(pressureRangesFinger: v),
      adapter: TextAdapter.nullableInt(),
    );

final Field<DeviceRuleProperties, int?> pressureRangesThumbProperty = _property(
  (p) => p.pressureRangesThumb,
  (p, v) => p.copyWith(pressureRangesThumb: v),
  adapter: TextAdapter.nullableInt(),
);

final Field<DeviceRuleProperties, int?> pressureRangesPalmProperty = _property(
  (p) => p.pressureRangesPalm,
  (p, v) => p.copyWith(pressureRangesPalm: v),
  adapter: TextAdapter.nullableInt(),
);

/// A read-only projection of the settings that marks one settings section.
SettingsField<Object?> _section(
  Object? Function(Config config) get, {
  bool Function(Config config)? backed,
}) => Field(get: get, set: (c, _) => c, test: backed);

final SettingsField<Object?> deviceRulesSection = _section(
  (c) => c.deviceRules,
  backed: (c) => c.deviceRules.isNotEmpty,
);

final SettingsField<Object?> effectGeneralSection = _section(
  (c) => [
    c.globalSettings.effectiveAutoreload,
    c.globalSettings.effectiveExternalVariableAccess,
  ],
);

final SettingsField<Object?> effectNotificationsSection = _section(
  (c) => c.globalSettings.effectiveNotificationsConfigError,
);

final SettingsField<Object?> effectEmergencyCombinationSection = _section(
  (c) => c.globalSettings.emergencyCombination,
);

SettingsField<Object?> devicePropertiesSection(DeviceType device) => _section(
  (c) => defaultDeviceRule(c, device)?.properties,
  backed: (c) => defaultDeviceRule(c, device) != null,
);

SettingsField<Object?> speedSection(DeviceType device) => _section(
  (c) => c.speedForDevice(device),
  backed: (c) => c.speedForDevice(device) != null,
);

DeviceRule? defaultDeviceRule(Config? config, DeviceType device) {
  if (config == null) return null;
  final index = _defaultDeviceRuleIndex(config, device);
  return index == null ? null : config.deviceRules[index];
}

Config _setDefaultDeviceProperties(
  Config config,
  DeviceType device,
  DeviceRuleProperties properties,
) {
  final index = _defaultDeviceRuleIndex(config, device);
  if (index != null) {
    final rules = List<DeviceRule>.of(config.deviceRules);
    if (properties.isEmpty) {
      rules.removeAt(index);
    } else {
      rules[index] = rules[index].copyWith(properties: properties);
    }
    return config.copyWith(deviceRules: rules);
  }
  final variable = _defaultDeviceVariable(device);
  if (properties.isEmpty || variable == null) return config;
  return config.copyWith(
    deviceRules: [
      ...config.deviceRules,
      DeviceRule(
        conditions: VariableCondition(
          variable: ConditionVariableRef.custom(variable),
          operator: ConditionOperator.equals,
          value: const ConditionValue.boolean(true),
        ),
        properties: properties,
      ),
    ],
  );
}

int? _defaultDeviceRuleIndex(Config config, DeviceType device) {
  final variable = _defaultDeviceVariable(device);
  if (variable == null) return null;
  final index = config.deviceRules.indexWhere(
    (rule) => switch (rule.conditions) {
      final VariableCondition conditions =>
        conditionVariableName(conditions.variable) == variable &&
            conditions.operator == ConditionOperator.equals &&
            conditions.value == const ConditionValue.boolean(true) &&
            !conditions.negate,
      _ => false,
    },
  );
  return index < 0 ? null : index;
}

String? _defaultDeviceVariable(DeviceType device) => switch (device) {
  DeviceType.mouse => 'mouse',
  DeviceType.keyboard => 'keyboard',
  DeviceType.touchpad => 'touchpad',
  DeviceType.touchscreen => 'touchscreen',
  DeviceType.pointer => null,
};
