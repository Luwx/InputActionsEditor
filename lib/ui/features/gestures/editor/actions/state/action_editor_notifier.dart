import 'package:collection/collection.dart';
import 'package:edit_tree/edit_tree.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/edits/action_edits.dart';
import 'package:input_actions_editor/domain/edit/edits/menu_edits.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/store/config_controller.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/actions/state/action_clipboard.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/actions/state/action_rows.dart';
import 'package:input_actions_editor/ui/features/gestures/gesture_support.dart';

part 'action_editor_notifier.freezed.dart';

final NotifierProviderFamily<
  ActionListEditorNotifier,
  ActionListEditorVm,
  ActionSource
>
actionListEditorProvider =
    NotifierProvider.family<
      ActionListEditorNotifier,
      ActionListEditorVm,
      ActionSource
    >(ActionListEditorNotifier.new);

final NotifierProviderFamily<
  ActionEditorNotifier,
  ActionEditorVm,
  ActionLocation
>
actionEditorProvider =
    NotifierProvider.family<
      ActionEditorNotifier,
      ActionEditorVm,
      ActionLocation
    >(
      ActionEditorNotifier.new,
    );

@freezed
abstract class ActionListEditorVm with _$ActionListEditorVm {
  const factory ActionListEditorVm({
    required List<TriggerAction> actions,
    required List<ActionRow> rows,
    required DirtyMarkState dirtyState,
    required List<TriggerAction>? savedActions,
  }) = _ActionListEditorVm;
}

@freezed
abstract class ActionEditorVm with _$ActionEditorVm {
  const factory ActionEditorVm({
    required ActionLocation location,
    required TriggerAction? action,
    required ActionKind kind,
    required bool showInterval,
    required bool showThreshold,
    required bool hasNonDefaultTriggerOptions,
  }) = _ActionEditorVm;

  const ActionEditorVm._();

  bool get exists => action != null;
}

enum ActionKind {
  command,
  input,
  plasmaShortcut,
  activateWindow,
  replaceText,
  sleep,
  function,
  group,
  contextMenu,
  raw,
  missing,
}

class ActionListEditorNotifier extends Notifier<ActionListEditorVm> {
  ActionListEditorNotifier(this.source);

  final ActionSource source;

  List<ActionRow> _rows = const [];

  // select compares rows with ==, and a fresh list is never equal to the last.
  List<ActionRow> _keepRows(List<ActionRow> next) =>
      const ListEquality<ActionRow>().equals(_rows, next)
      ? _rows
      : _rows = next;

  @override
  ActionListEditorVm build() {
    final actions =
        selectSession(ref, (s) => s.actions(source))?.unlockView ?? const [];
    return ActionListEditorVm(
      actions: actions,
      rows: _keepRows(flattenActionRows(actions)),
      dirtyState: selectSession(ref, (s) => s.actionListDirty(source)),
      savedActions: selectSession(
        ref,
        (s) => s.savedActions(source),
      )?.unlockView,
    );
  }

  void _edit(void Function(ConfigTree tree) body) =>
      ref.read(configControllerProvider.notifier).edit(body);

  void add(Action action, {int? parentKey}) => _edit(
    (tree) => tree.addAction(
      source,
      TriggerAction(action: action),
      parentKey: parentKey,
    ),
  );

  void remove(List<int> keys) => _edit((tree) => tree.removeActions(keys));

  void duplicate(List<int> keys) =>
      _edit((tree) => tree.duplicateActions(keys));

  void move(List<int> keys, {int? beforeKey, int? newParentKey}) => _edit(
    (tree) => tree.moveActions(
      source,
      keys,
      beforeKey: beforeKey,
      newParentKey: newParentKey,
    ),
  );

  void insert(
    List<TriggerAction> actions, {
    int? afterKey,
    int? parentKey,
  }) => _edit(
    (tree) => tree.insertActions(
      source,
      actions,
      afterKey: afterKey,
      parentKey: parentKey,
    ),
  );

  /// Puts [keys] on the clipboard, in the order they appear in the tree.
  Future<void> copy(List<int> keys) async {
    final session = ref.read(configSessionProvider);
    final actions = [
      for (final row in state.rows)
        if (keys.contains(row.editId)) ?session.action(row.location),
    ];
    if (actions.isNotEmpty) await ActionClipboard.write(actions);
  }

  /// Pastes the clipboard next to [anchorKey]: inside it when it is a group,
  /// otherwise straight after it, which keeps the actions in the anchor's own
  /// group. A null anchor appends to the root level. False when the clipboard
  /// holds no actions to paste.
  Future<bool> paste(int? anchorKey) async {
    final actions = await ActionClipboard.read();
    if (actions.isEmpty) return false;
    final anchor = state.rows
        .where((row) => row.editId == anchorKey)
        .firstOrNull;
    if (anchor != null && anchor.isGroup) {
      insert(actions, parentKey: anchor.editId);
    } else {
      insert(actions, afterKey: anchor?.editId);
    }
    return true;
  }

  void setEnabled(List<int> keys, {required bool enabled}) => _edit(
    (tree) => tree.setActionsEnabled(keys, enabled: enabled),
  );

  /// Restores the whole action list to its last-saved value as one undo step.
  void revert() => _edit((tree) => tree.actions(source)?.revert());
}

class ActionEditorNotifier extends Notifier<ActionEditorVm> {
  ActionEditorNotifier(this.location);

  final ActionLocation location;

  @override
  ActionEditorVm build() {
    final action = selectSession(ref, (s) => s.action(location));
    return ActionEditorVm(
      location: location,
      action: action,
      kind: _kindOf(action?.action),
      showInterval: action?.on?.allowsInterval ?? false,
      showThreshold:
          action != null && (action.on ?? TriggerOn.end).allowsThreshold,
      hasNonDefaultTriggerOptions: actionHasNonDefaultTriggerOptions(action),
    );
  }

  ConfigController get _config => ref.read(configControllerProvider.notifier);

  TrackedValue<TriggerAction>? _cell(ConfigTree tree) =>
      tree.action(location)?.data;

  void replaceInputEntries(List<InputEntry> entries) =>
      _config.setField(_cell, actionInputEntriesField, entries);

  void setTriggerOn(TriggerOn on) => _config.edit(
    (tree) => tree.setActionTriggerOn(location, on),
  );

  void setConflicting(bool conflicting) => _config.edit((
    tree,
  ) {
    final entity = tree.action(location);
    final gesture = entity?.gesture?.draft;
    if (entity == null) return;
    entity.data.update((a) => a.copyWith(conflicting: conflicting));
    final on = entity.data.value.on ?? TriggerOn.end;
    if (gesture != null &&
        on is TriggerOn &&
        !supportedTriggerOnOptions(
          gesture,
          conflicting: conflicting,
        ).contains(on)) {
      tree.setActionTriggerOn(location, TriggerOn.end);
    }
  });

  void revertConflicting() {
    final saved = ref.read(configSessionProvider).savedAction(location);
    if (saved != null) setConflicting(saved.conflicting);
  }

  /// Adds [item] inside the submenu [parentKey], or right after [afterKey], or
  /// last. Returns the key it was given.
  int addMenuItem(MenuItem item, {int? parentKey, int? afterKey}) {
    final key = reserveNodeId();
    _config.edit(
      (tree) => tree.addMenuItem(
        location,
        item.copyWith(editId: key),
        parentKey: parentKey,
        afterKey: afterKey,
      ),
    );
    return key;
  }

  void removeMenuItem(int key) =>
      _config.edit((tree) => tree.removeMenuItem(key));

  void moveMenuItem(int key, {int? beforeKey, int? newParentKey}) =>
      _config.edit(
        (tree) => tree.moveMenuItem(
          location,
          key,
          beforeKey: beforeKey,
          newParentKey: newParentKey,
        ),
      );

  void setMenuItemIcon(int key, String? icon) => _config.edit(
    (tree) => tree.updateMenuItem(
      key,
      (item) => switch (item) {
        final ActionMenuItem item => item.copyWith(icon: icon),
        final SubMenuItem item => item.copyWith(icon: icon),
        _ => item,
      },
    ),
  );

  void replaceTextRules(List<TextSubstitutionRule> rules) =>
      _config.setField(_cell, actionRulesField, rules);
}

ActionKind _kindOf(Action? action) => switch (action) {
  CommandAction() => ActionKind.command,
  InputAction() => ActionKind.input,
  PlasmaShortcutAction() => ActionKind.plasmaShortcut,
  ActivateWindowAction() => ActionKind.activateWindow,
  ReplaceTextAction() => ActionKind.replaceText,
  SleepAction() => ActionKind.sleep,
  FunctionAction() => ActionKind.function,
  ActionGroup() => ActionKind.group,
  ContextMenuAction() => ActionKind.contextMenu,
  RawAction() => ActionKind.raw,
  null => ActionKind.missing,
};

bool actionHasNonDefaultTriggerOptions(TriggerAction? action) =>
    action != null &&
    (action.on != null ||
        action.conditions != null ||
        action.interval != null ||
        action.threshold != null ||
        (action.limit != null && action.limit != 0) ||
        !action.conflicting);
