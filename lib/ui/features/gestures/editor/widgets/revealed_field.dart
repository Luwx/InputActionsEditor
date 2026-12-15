import 'dart:async';

import 'package:edit_tree/edit_tree.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/store/edit_reveal_provider.dart';
import 'package:input_actions_editor/ui/common/attention_flash.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/state/edit_location_scope.dart';

/// Marks [child] as the editor for [field]: when an undo or redo changes that
/// field, the row flashes, label and control together, and scrolls into view.
///
/// Reads the location from the enclosing [EditLocationScope], so an action
/// field resolves against its action and everything else against the gesture.
class RevealedField extends HookConsumerWidget {
  const RevealedField({required this.field, required this.child, super.key});

  final Field<Object?, Object?> field;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = EditLocationScope.maybeOf(context);
    final id =
        scope?.action?.editId ?? scope?.group?.editId ?? scope?.gesture?.editId;
    final trigger = ref.watch(
      editRevealProvider.select(
        (reveal) => reveal != null && id != null && reveal.changed(id, [field])
            ? reveal.ticket
            : null,
      ),
    );

    final anchor = useMemoized(GlobalKey.new);
    useEffect(() {
      if (trigger == null) return null;
      var cancelled = false;
      Future<void> bringIntoView() async {
        await WidgetsBinding.instance.endOfFrame;
        if (cancelled) return;
        final row = anchor.currentContext;
        if (row == null || !row.mounted || _isFullyVisible(row)) return;
        await Scrollable.ensureVisible(
          row,
          alignment: 0.15,
          duration: Durations.short4,
          curve: Easing.standard,
        );
      }

      unawaited(bringIntoView());
      return () => cancelled = true;
    }, [trigger]);

    return KeyedSubtree(
      key: anchor,
      child: AttentionFlash.expanded(
        trigger: trigger,
        borderRadius: BorderRadius.circular(12),
        strength: 0.15,
        pulseDuration: const Duration(seconds: 1),
        child: child,
      ),
    );
  }
}

/// Whether the whole row already sits inside its viewport, in which case
/// scrolling would only shuffle something the reader is looking at.
bool _isFullyVisible(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return false;
  final viewport = RenderAbstractViewport.maybeOf(box);
  final position = Scrollable.maybeOf(context)?.position;
  if (viewport == null || position == null || !position.hasContentDimensions) {
    return false;
  }
  final top = viewport.getOffsetToReveal(box, 0).offset;
  final bottom = viewport.getOffsetToReveal(box, 1).offset;
  return position.pixels <= top && position.pixels >= bottom;
}
