import 'package:edit_tree/edit_tree.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/condition.dart';
import 'package:input_actions_editor/model/enums.dart';

typedef ActionField<T> = Field<TriggerAction, T>;

ActionField<T> _action<T>(
  T? Function(TriggerAction action) get,
  TriggerAction Function(TriggerAction action, T value) set, {
  T? defaultValue,
  TextAdapter<T>? adapter,
}) => Field(
  get: get,
  set: set,
  defaultValue: defaultValue,
  adapter: adapter,
);

ActionField<T> _actionCase<C extends Action, T>(
  T? Function(C action) get,
  C Function(C action, T value) set, {
  T? defaultValue,
  TextAdapter<T>? adapter,
}) => Field(
  get: (a) => get(a.action as C),
  set: (a, v) => a.copyWith(action: set(a.action as C, v)),
  test: (a) => a.action is C,
  defaultValue: defaultValue,
  adapter: adapter,
);

final ActionField<String> actionCommandField =
    _actionCase<CommandAction, String>(
      (a) => a.command,
      (a, v) => a.copyWith(command: v),
    );

final ActionField<bool> actionWaitField = _actionCase<CommandAction, bool>(
  (a) => a.wait,
  (a, v) => a.copyWith(wait: v),
  defaultValue: false,
);

final ActionField<String> actionComponentField =
    _actionCase<PlasmaShortcutAction, String>(
      (a) => a.component,
      (a, v) => a.copyWith(component: v),
    );

final ActionField<String> actionShortcutField =
    _actionCase<PlasmaShortcutAction, String>(
      (a) => a.shortcut,
      (a, v) => a.copyWith(shortcut: v),
    );

final ActionField<String> actionWindowIdField =
    _actionCase<ActivateWindowAction, String>(
      (a) => a.windowId,
      (a, v) => a.copyWith(windowId: v),
    );

final ActionField<List<TextSubstitutionRule>> actionRulesField =
    _actionCase<ReplaceTextAction, List<TextSubstitutionRule>>(
      (a) => a.rules,
      (a, v) => a.copyWith(rules: v),
    );

final ActionField<int> actionDurationField = _actionCase<SleepAction, int>(
  (a) => a.milliseconds,
  (a, v) => a.copyWith(milliseconds: v),
);

final ActionField<String> actionExpressionField =
    _actionCase<FunctionAction, String>(
      (a) => a.expression,
      (a, v) => a.copyWith(expression: v),
    );

final ActionField<String> actionRawField = _actionCase<RawAction, String>(
  (a) => a.raw,
  (a, v) => a.copyWith(raw: v),
);

final ActionField<List<InputEntry>> actionInputEntriesField =
    _actionCase<InputAction, List<InputEntry>>(
      (a) => a.entries,
      (a, v) => a.copyWith(entries: v),
    );

final ActionField<int?> actionInputDelayField = _actionCase<InputAction, int?>(
  (a) => a.delay,
  (a, v) => a.copyWith(delay: v),
  adapter: TextAdapter.nullableInt(),
);

final ActionField<TriggerOnValue> actionTriggerOnField = _action(
  (a) => a.on,
  (a, v) => a.copyWith(on: v),
  defaultValue: TriggerOn.end,
);

final ActionField<String?> actionIntervalField = _action(
  (a) => a.interval,
  (a, v) => a.copyWith(interval: v),
  adapter: TextAdapter.nullableText(),
);

final ActionField<String?> actionThresholdField = _action(
  (a) => a.threshold,
  (a, v) => a.copyWith(threshold: v),
  adapter: TextAdapter.nullableText(),
);

final ActionField<int?> actionLimitField = _action(
  (a) => a.limit,
  (a, v) => a.copyWith(limit: v),
  adapter: TextAdapter.nullableInt(),
);

final ActionField<bool> actionEnabledField = _action(
  (a) => a.enabled,
  (a, v) => a.copyWith(enabled: v),
  defaultValue: true,
);

final ActionField<bool> actionConflictingField = _action(
  (a) => a.conflicting,
  (a, v) => a.copyWith(conflicting: v),
);

final ActionField<Condition?> actionConditionsField = _action(
  (a) => a.conditions,
  (a, v) => a.copyWith(conditions: v),
);

final List<ActionField<Object?>> _actionDefaults = [
  actionWaitField,
  actionTriggerOnField,
  actionEnabledField,
];

TriggerAction normalizeAction(TriggerAction action) =>
    _actionDefaults.fold(action, (action, field) => field.normalize(action));
