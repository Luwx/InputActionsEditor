import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:input_actions_editor/app_state/app_router.dart';
import 'package:input_actions_editor/domain/edit/config_queries.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/store/config_controller.dart';
import 'package:input_actions_editor/ui/common/rename_dialog.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/actions/state/action_clipboard.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/actions/state/action_paste_request.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/gesture_editor_actions.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/state/gesture_editor_notifier.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/trigger/sections/stroke/stroke_commands.dart';
import 'package:input_actions_editor/ui/features/gestures/list/state/gesture_commands.dart';
import 'package:input_actions_editor/ui/l10n/context_ext.dart';

Future<void> copyGestureYaml(
  BuildContext context,
  GestureLocation location,
  Object gesture,
) async {
  await Clipboard.setData(
    ClipboardData(
      text: gestureYamlSnippet(device: location.device, gesture: gesture),
    ),
  );
  if (!context.mounted) return;
  showFToast(
    context: context,
    title: Text(context.l10n.gestureCopyYamlSuccess),
    suffixBuilder: (context, entry) => FButton.icon(
      onPress: entry.dismiss,
      child: const Icon(FLucideIcons.x),
    ),
    duration: const Duration(seconds: 3),
  );
}

/// Runs [change] and scrolls the last gesture it added into view.
Future<T> revealAddedGestures<T>(
  WidgetRef ref,
  FutureOr<T> Function() change,
) async {
  Iterable<(DeviceType, int, int?)> gestures(Config config) sync* {
    for (final device in DeviceType.values) {
      for (final (index, gesture) in config.gesturesForDevice(device).indexed) {
        yield (device, index, gesture.common.editId);
      }
    }
  }

  final before = {
    for (final (_, _, id) in gestures(ref.read(draftConfigProvider))) id,
  };
  final result = await change();
  final draft = ref.read(draftConfigProvider);
  final added = gestures(draft).where((g) => !before.contains(g.$3)).lastOrNull;
  if (added != null) {
    ref.read(gestureRedirectTargetProvider.notifier).state = gestureLocationAt(
      draft,
      added.$1,
      added.$2,
    );
  }
  return result;
}

/// Pastes strokes or actions into [open], or else gestures after it.
Future<void> pasteFromClipboard(WidgetRef ref, GestureLocation? open) async {
  if (open != null) {
    if (holdsStrokes(ref, open) && await pasteStrokes(ref, open)) return;
    if ((await ActionClipboard.read()).isNotEmpty) {
      ref
          .read(actionPasteRequestProvider.notifier)
          .request(ActionSource.gesture(open.editId));
      return;
    }
  }
  final filter = ref.read(deviceFilterProvider);
  await revealAddedGestures(
    ref,
    () => ref
        .read(gestureCommandsProvider)
        .pasteGestures(
          after: open,
          devices: filter != null ? [filter] : DeviceType.values,
        ),
  );
}

void duplicateGestureAndSelect(
  BuildContext context,
  WidgetRef ref,
  GestureLocation location,
) {
  ref.read(gestureEditorProvider(location).notifier).duplicate();
  // The copy sits right after the original and only gets its editId once the
  // edit lands, so its identity location is resolved from the updated draft.
  final draft = ref.read(configControllerProvider).value?.draft;
  final index = gestureIndexOf(draft, location);
  final copy = index == null
      ? null
      : gestureLocationAt(draft, location.device, index + 1);
  if (copy != null) context.redirectToGesture(copy);
}

Future<void> showGestureRenameDialog(
  BuildContext context,
  WidgetRef ref,
  GestureLocation location,
) {
  final gesture = gestureAt(ref.read(draftConfigProvider), location);
  if (gesture == null) return Future.value();
  return showRenameDialog(
    context,
    title: context.l10n.renameDialogTitle,
    initial: gesture.common.name ?? '',
    confirmLabel: context.l10n.actionRename,
    allowEmpty: true,
    onConfirm: (name) =>
        ref.read(gestureCommandsProvider).renameGesture(location, name.trim()),
  );
}
