import 'package:collection/collection.dart';
import 'package:edit_tree/edit_tree.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/store/config_controller.dart';

/// See [ConfigController.tagEdits].
void tagEdits(BuildContext context, Object source, VoidCallback run) =>
    ProviderScope.containerOf(
      context,
    ).read(configControllerProvider.notifier).tagEdits(source, run);

class EditableField<T> {
  const EditableField({
    required this.field,
    required this.value,
    required this.dirty,
    required this.onChanged,
    required this.onRevert,
    this.mixed = false,
  });

  /// What an undo of this field reveals, and how it reads as text.
  final Field<Object?, T> field;
  final T value;
  final DirtyMarkState dirty;
  final ValueChanged<T> onChanged;
  final VoidCallback? onRevert;

  /// True when this field is read across a bulk selection whose members
  /// disagree on the value. The reported [value] is then a neutral placeholder.
  final bool mixed;

  bool get isDirty => dirty.isDirty;

  EditableField<T> withValue(T value) => EditableField<T>(
    field: field,
    value: value,
    dirty: dirty,
    onChanged: onChanged,
    onRevert: onRevert,
    mixed: mixed,
  );

  String get text => field.adapter.format(value);

  void onTextChanged(TextEditingValue value) {
    if (field.adapter.parse(value.text) case (final parsed,)) {
      onChanged(parsed);
    }
  }
}

extension FieldAccess on WidgetRef {
  EditableField<T> bind<V extends Object, T>(
    int? id,
    Field<V, T> field, {
    DirtyMarkState? dirty,
    T Function()? fallback,
  }) {
    final controller = read(configControllerProvider.notifier);
    TrackedValue<V>? target(ConfigTree tree) {
      final node = id == null ? tree.root : tree.node<EditNode<V>>(id);
      return node is EditNode<V> ? node.data : null;
    }

    final current = watch(
      configControllerProvider.select(
        (s) => _read(s.requireValue, id, field),
      ),
    );
    final state = dirty ?? current.dirty;
    return EditableField<T>(
      field: field,
      value: current.readable ? current.value as T : _fallback(field, fallback),
      dirty: state,
      onChanged: (value) => controller.setField(target, field, value),
      onRevert: state.canRevert
          ? () => controller.revertField(target, field)
          : null,
    );
  }

  EditableField<T> settingsField<T>(
    SettingsField<T> field, {
    DirtyMarkState? dirty,
  }) => bind(null, field, dirty: dirty);

  EditableField<T> groupField<T>(
    GestureGroupLocation location,
    GroupField<T> field,
  ) => bind(location.editId, field);

  EditableField<T> menuItemField<T>(
    MenuItemLocation location,
    MenuItemField<T> field, {
    T Function()? fallback,
  }) => bind(location.itemId, field, fallback: fallback);

  /// Reads [field] reduced across [selection] and writes by fanning the new
  /// value out to every selected gesture as one undo step.
  EditableField<T> bulkField<T>(
    Set<GestureLocation> selection,
    GestureField<T> field, {
    T Function()? fallback,
  }) {
    final controller = read(configControllerProvider.notifier);
    final current = watch(
      configControllerProvider.select(
        (s) => _reduce(s.requireValue, selection, field),
      ),
    );
    return EditableField<T>(
      field: field,
      value: current.readable && !current.mixed
          ? current.value as T
          : _fallback(field, fallback, current.value),
      dirty: DirtyMarkState.clean,
      mixed: current.mixed,
      onChanged: (value) => controller.edit((tree) {
        for (final location in selection) {
          final cell = tree.gesture(location)?.data;
          if (cell == null || !field.canRead(cell.value)) continue;
          cell.value = field.write(cell.value, value);
        }
      }),
      onRevert: null,
    );
  }
}

T _fallback<T>(
  Field<Object?, T> field,
  T Function()? fallback, [
  Object? otherwise,
]) {
  if (fallback != null) return fallback();
  if (field.defaultValue case final value?) return value;
  return (null is T ? null : otherwise) as T;
}

({bool readable, Object? value, DirtyMarkState dirty})
_read<V extends Object, T>(
  EditSession session,
  int? id,
  Field<V, T> field,
) {
  final value = session.value<V>(id);
  if (value == null || !field.canRead(value)) {
    return (readable: false, value: null, dirty: DirtyMarkState.clean);
  }
  return (
    readable: true,
    value: field.read(value),
    dirty: field.dirtyBetween(value, session.savedValue<V>(id)),
  );
}

const DeepCollectionEquality _deepEquality = DeepCollectionEquality();

({bool readable, Object? value, bool mixed}) _reduce<T>(
  EditSession session,
  Iterable<GestureLocation> selection,
  GestureField<T> field,
) {
  final values = [
    for (final location in selection)
      if (session.gesture(location) case final gesture?
          when field.canRead(gesture))
        field.read(gesture),
  ];
  if (values.isEmpty) return (readable: false, value: null, mixed: false);
  final shared = values.first;
  final mixed = values.any((value) => !_deepEquality.equals(value, shared));
  return (readable: true, value: shared, mixed: mixed);
}
