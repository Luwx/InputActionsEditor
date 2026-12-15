import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/condition.dart';
import 'package:input_actions_editor/model/enums.dart';

part 'trigger_common.freezed.dart';

@freezed
abstract class TriggerCommon with _$TriggerCommon {
  const factory TriggerCommon({
    String? name,

    /// KWin does not yet read this field; setting it to false is UI-only until
    /// native support is added to the effect.
    bool? enabled,
    String? id,
    @Default([]) List<MouseButtonValue> mouseButtons,
    @Default(false) bool mouseButtonsExactOrder,
    Condition? conditions,
    Condition? endConditions,
    bool? blockEvents,
    bool? clearModifiers,
    int? resumeTimeout,
    bool? setLastTrigger,

    /// Either a single number or "min-max" string.
    String? threshold,
    bool? accelerated,
    @Default({}) Map<String, Object?> extra,
    @Default([]) List<TriggerAction> actions,

    /// The editing entity's id, in memory only; never serialized.
    int? editId,
  }) = _TriggerCommon;
}

@freezed
abstract class MotionCommon with _$MotionCommon {
  const factory MotionCommon({TriggerSpeed? speed, bool? lockPointer}) =
      _MotionCommon;
}
