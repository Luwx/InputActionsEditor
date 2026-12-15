import 'package:edit_tree/edit_tree.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/ui/helpers/editable_field.dart';

class EditLocationScope extends InheritedWidget {
  const EditLocationScope({
    required super.child,
    this.gesture,
    this.action,
    this.group,
    this.bulk,
    super.key,
  }) : assert(
         gesture != null || action != null || group != null || bulk != null,
         'EditLocationScope requires a gesture, action, group, or bulk target.',
       );

  final GestureLocation? gesture;
  final ActionLocation? action;

  /// The group whose shared properties this subtree edits.
  final GestureGroupLocation? group;

  /// When set, scoped field reads/writes apply across this whole selection (the
  /// bulk-edit page). Resolved before the single-location targets.
  final Set<GestureLocation>? bulk;

  static EditLocationScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EditLocationScope>();

  static GestureLocation gestureOf(BuildContext context) {
    final scope = maybeOf(context);
    final location = scope?.gesture;
    if (location == null) {
      throw FlutterError(
        'No GestureLocation found. Wrap this subtree in EditLocationScope.',
      );
    }
    return location;
  }

  static DeviceType? deviceOf(BuildContext context) {
    final scope = maybeOf(context);
    return scope?.group?.device ??
        scope?.gesture?.device ??
        scope?.bulk?.firstOrNull?.device;
  }

  static ActionLocation actionOf(BuildContext context) {
    final location = maybeOf(context)?.action;
    if (location == null) {
      throw FlutterError(
        'No ActionLocation found. Wrap this subtree in EditLocationScope.',
      );
    }
    return location;
  }

  @override
  bool updateShouldNotify(EditLocationScope oldWidget) =>
      gesture != oldWidget.gesture ||
      action != oldWidget.action ||
      group != oldWidget.group ||
      !setEquals(bulk, oldWidget.bulk);
}

extension EditLocationContext on BuildContext {
  GestureLocation get gestureLocation => EditLocationScope.gestureOf(this);
  ActionLocation get actionLocation => EditLocationScope.actionOf(this);
}

extension ScopedFieldAccess on WidgetRef {
  /// Across the selection on the bulk-edit page.
  EditableField<T> gestureField<T>(
    BuildContext context,
    GestureField<T> field, {
    DirtyMarkState? dirty,
    T Function()? fallback,
  }) {
    final bulk = EditLocationScope.maybeOf(context)?.bulk;
    if (bulk != null) return bulkField<T>(bulk, field, fallback: fallback);
    final location = context.gestureLocation;
    return bind(
      location.editId,
      field,
      dirty: dirty,
      fallback: fallback,
    );
  }

  EditableField<T> actionField<T>(
    BuildContext context,
    ActionField<T> field, {
    DirtyMarkState? dirty,
    T Function()? fallback,
  }) {
    final location = context.actionLocation;
    return bind(
      location.editId,
      field,
      dirty: dirty,
      fallback: fallback,
    );
  }

  /// Null when the scope has no counterpart among [field] and [groupField].
  EditableField<T>? scopedField<T>(
    BuildContext context, {
    GestureField<T>? field,
    GroupField<T>? groupField,
  }) {
    final group = EditLocationScope.maybeOf(context)?.group;
    if (group != null) {
      return groupField == null ? null : this.groupField(group, groupField);
    }
    return field == null ? null : gestureField(context, field);
  }
}
