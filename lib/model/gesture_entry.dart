import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:input_actions_editor/model/condition.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/finger_range.dart';
import 'package:input_actions_editor/model/gesture.dart';

part 'gesture_entry.freezed.dart';

/// One entry of a device's gesture tree: a gesture, or a group containing a
/// subtree. Membership is containment, groups have no serialized identity.
@freezed
sealed class GestureEntry with _$GestureEntry {
  const factory GestureEntry.single(Gesture gesture) = SingleGesture;

  const factory GestureEntry.group({
    @Default('') String name,
    @Default(true) bool enabled,

    /// Conditions the daemon applies to every gesture in this group. Unlike
    /// the shared properties below, conditions genuinely compose: the daemon
    /// AND-merges a group's conditions into each descendant's own.
    Condition? conditions,

    /// Shared trigger properties. The daemon copies each of these onto every
    /// gesture in the subtree that does not set the key itself, see
    /// [GestureGroup] docs on why a descendant setting the same key is an
    /// unresolvable conflict rather than an override.
    String? id,
    String? threshold,
    int? resumeTimeout,
    bool? accelerated,
    bool? blockEvents,
    bool? clearModifiers,
    bool? setLastTrigger,
    Condition? endConditions,
    List<MouseButtonValue>? mouseButtons,
    bool? mouseButtonsExactOrder,
    FingerRange? fingers,
    TriggerSpeed? speed,
    bool? instant,
    bool? lockPointer,

    /// Unmodelled properties of the group node, preserved for round-trip.
    @Default(<String, dynamic>{}) Map<String, dynamic> extra,
    @Default(<GestureEntry>[]) List<GestureEntry> children,

    /// The editing entity's id, in memory only; never serialized.
    int? editId,
  }) = GestureGroup;

  const GestureEntry._();

  /// Gestures in this subtree, depth-first.
  Iterable<Gesture> get gestures sync* {
    switch (this) {
      case SingleGesture(:final gesture):
        yield gesture;
      case GestureGroup(:final children):
        for (final child in children) {
          yield* child.gestures;
        }
    }
  }
}
