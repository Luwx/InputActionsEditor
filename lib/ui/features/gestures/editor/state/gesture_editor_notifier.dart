import 'package:edit_tree/edit_tree.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:input_actions_editor/domain/edit/edits/gesture_edits.dart';
import 'package:input_actions_editor/domain/edit/edits/stroke_edits.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/gesture.dart';
import 'package:input_actions_editor/model/mouse_gesture.dart';
import 'package:input_actions_editor/model/stroke.dart';
import 'package:input_actions_editor/model/trigger_common.dart';
import 'package:input_actions_editor/store/config_controller.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/gesture_editor_actions.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/state/edit_location_scope.dart';

part 'gesture_editor_notifier.freezed.dart';

final NotifierProviderFamily<
  GestureEditorNotifier,
  GestureEditorState,
  GestureLocation
>
gestureEditorProvider =
    NotifierProvider.family<
      GestureEditorNotifier,
      GestureEditorState,
      GestureLocation
    >(GestureEditorNotifier.new);

@freezed
abstract class GestureEditorState with _$GestureEditorState {
  const factory GestureEditorState({
    required GestureLocation location,
    required Gesture? gesture,
    required TriggerCommon? common,
    required DirtyMarkState triggerDirtyState,
    required Gesture? savedGesture,
  }) = _GestureEditorState;

  const GestureEditorState._();

  bool get exists => gesture != null && common != null;
}

class GestureEditorNotifier extends Notifier<GestureEditorState> {
  GestureEditorNotifier(this.location);

  final GestureLocation location;

  ConfigController get _config => ref.read(configControllerProvider.notifier);

  @override
  GestureEditorState build() {
    final gesture = selectSession(ref, (s) => s.gesture(location));
    return GestureEditorState(
      location: location,
      gesture: gesture,
      common: gesture?.common,
      triggerDirtyState: selectSession(
        ref,
        (s) => s.triggerConfigDirty(location),
      ),
      savedGesture: selectSession(ref, (s) => s.savedGesture(location)),
    );
  }

  void updateCommon(TriggerCommon Function(TriggerCommon) update) =>
      _config.edit(
        (tree) => tree.updateCommon(location, update),
        slot: location,
      );

  void rename(String name) {
    updateCommon((common) => common.copyWith(name: name.isEmpty ? null : name));
  }

  void setEnabled(bool enabled) {
    updateCommon((common) => common.copyWith(enabled: enabled ? null : false));
  }

  void resetDefaults(Object gesture) => _config.edit((tree) {
    tree.updateGesture(
      location,
      (_) => resetGestureToDefaults(gesture) as Gesture,
    );
    tree.gesture(location)?.actions.items = const [];
  });

  void duplicate() => _config.edit(
    (tree) => tree.duplicateGestures([location]),
  );

  void delete() => _config.edit((tree) => tree.removeGestures([location]));

  void updateGesture(Object Function(Object) update) => _config.edit(
    (tree) => tree.updateGesture(location, (g) => update(g) as Gesture),
    slot: location,
  );

  void removeRawOption(String option) {
    final extra = state.common?.extra;
    if (extra == null) return;
    _config.edit(
      (tree) => tree.updateCommon(
        location,
        (common) => common.copyWith(extra: {...extra}..remove(option)),
      ),
    );
  }

  void renameStroke(String data, String? name) =>
      _config.edit((tree) => tree.renameStroke(data, name));

  void insertStrokes(List<Stroke> strokes, {int? at}) => _config.edit(
    (tree) => tree.insertStrokes(location, strokes, at: at),
  );

  void updateMouse(MouseGesture Function(MouseGesture) update) =>
      updateGesture((g) => update(g as MouseGesture));

  /// The whole gesture, actions included, back to its saved state.
  void discardChanges() => _config.edit(
    (tree) => tree.gesture(location)?.revert(),
  );

  void revertTriggerConfig(Gesture saved) {
    updateGesture((g) {
      final current = g as Gesture;
      return saved.withCommon(
        saved.common.copyWith(
          name: current.common.name,
          enabled: current.common.enabled,
        ),
      );
    });
  }
}

extension ScopedGestureAccess on WidgetRef {
  /// Null where there is no single gesture, such as a group's page.
  T? selectScopedGesture<T>(
    BuildContext context,
    T? Function(Gesture? gesture) select,
  ) {
    final scope = EditLocationScope.maybeOf(context);
    final location = scope?.gesture;
    if (location == null) return null;
    return watch(
      gestureEditorProvider(location).select((s) => select(s.gesture)),
    );
  }
}
