import 'package:edit_tree/edit_tree.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/gesture.dart';
import 'package:meta/meta.dart';

typedef _Snapshot = ({
  Object draft,
  Object? saved,
  DirtyMarkState dirty,
  DirtyMarkState? actionsDirty,
  Gesture? gesture,
});

@immutable
final class EditSession {
  EditSession(ConfigRoot root)
    : draft = root.draft,
      saved = root.saved,
      settingsDirty = root.settings.dirty,
      gesturesDirty = root.gesturesDirty,
      _nodes = _capture(root);

  final Config draft;
  final Config? saved;
  final DirtyMarkState settingsDirty;
  final DirtyMarkState gesturesDirty;
  final Map<int, _Snapshot> _nodes;

  static Map<int, _Snapshot> _capture(ConfigRoot root) {
    final nodes = <int, _Snapshot>{};
    void visit(EditNode<Object> node, Gesture? parentGesture) {
      final gesture = node is GestureNode ? node.draft : parentGesture;
      nodes[node.id] = (
        draft: node.draft,
        saved: node.saved,
        dirty: node.dirty,
        actionsDirty: switch (node) {
          GestureNode() => node.actions.subtreeDirty,
          MenuItemNode() when node.draft is ActionMenuItem =>
            node.actions.subtreeDirty,
          _ => null,
        },
        gesture: gesture,
      );
      for (final list in node.childLists) {
        for (final child in list.items) {
          visit(child, gesture);
        }
      }
    }

    visit(root, null);
    return nodes;
  }

  bool get isDirty => settingsDirty.isDirty || gesturesDirty.isDirty;

  bool get canDiscard => saved != null && isDirty;

  V? value<V extends Object>(int? id) {
    final value = id == null ? draft : _nodes[id]?.draft;
    return value is V ? value : null;
  }

  V? savedValue<V extends Object>(int? id) {
    final value = id == null ? saved : _nodes[id]?.saved;
    return value is V ? value : null;
  }

  Gesture? gesture(GestureLocation location) => value<Gesture>(location.editId);

  Gesture? savedGesture(GestureLocation location) =>
      savedValue<Gesture>(location.editId);

  Gesture? gestureOf(ActionLocation location) =>
      _nodes[location.editId]?.gesture;

  TriggerAction? action(ActionLocation location) =>
      value<TriggerAction>(location.editId);

  TriggerAction? savedAction(ActionLocation location) =>
      savedValue<TriggerAction>(location.editId);

  IList<TriggerAction>? actions(ActionSource source) =>
      _actions(_nodes[source.parentId]?.draft);

  IList<TriggerAction>? savedActions(ActionSource source) =>
      _actions(_nodes[source.parentId]?.saved);

  static IList<TriggerAction>? _actions(Object? parent) => switch (parent) {
    Gesture() => IList(parent.common.actions),
    ActionMenuItem() => IList(parent.actions),
    _ => null,
  };

  DirtyMarkState gestureDirty(GestureLocation location) =>
      _nodes[location.editId]?.dirty ?? DirtyMarkState.clean;

  DirtyMarkState actionDirty(ActionLocation location) =>
      _nodes[location.editId]?.dirty ?? DirtyMarkState.clean;

  DirtyMarkState actionListDirty(ActionSource source) =>
      _nodes[source.parentId]?.actionsDirty ?? DirtyMarkState.clean;

  DirtyMarkState triggerConfigDirty(GestureLocation location) {
    final current = gesture(location);
    if (current == null) return DirtyMarkState.clean;
    final saved = savedGesture(location);
    if (saved == null) return DirtyMarkState.newUnsaved;
    final aligned = current.withCommon(
      current.common.copyWith(
        name: saved.common.name,
        enabled: saved.common.enabled,
        actions: saved.common.actions,
      ),
    );
    return normalizeGesture(aligned) == normalizeGesture(saved)
        ? DirtyMarkState.clean
        : DirtyMarkState.changedFromSaved;
  }

  DirtyMarkState settingsFieldDirty(SettingsField<Object?> field) =>
      field.dirtyBetween(draft, saved);
}
