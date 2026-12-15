import 'package:collection/collection.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/stroke.dart';

extension StrokeEdits on ConfigTree {
  void renameStroke(String data, String? name) {
    for (final entity in gestures) {
      final strokes = _strokesOf(entity);
      if (strokes == null || !strokes.any((s) => s.data == data)) continue;
      entity.data.update(
        (gesture) => gestureStrokesField.write(gesture, [
          for (final stroke in strokes)
            stroke.data == data ? Stroke(data, name: name) : stroke,
        ]),
      );
    }
  }

  /// Takes the name a known twin of each stroke already has, otherwise its
  /// own name made unique.
  void insertStrokes(
    GestureLocation location,
    List<Stroke> strokes, {
    int? at,
  }) {
    final entity = gesture(location);
    final current = entity == null ? null : _strokesOf(entity);
    if (entity == null || current == null) return;
    final known = [for (final other in gestures) ...?_strokesOf(other)];
    final inserted = <Stroke>[];
    for (final Stroke(:data, :name) in strokes) {
      final twinName = known
          .where((stroke) => stroke.data == data)
          .map((twin) => twin.name)
          .nonNulls
          .firstOrNull;
      final stroke = Stroke(
        data,
        name: twinName ?? (name == null ? null : _freeName(known, data, name)),
      );
      known.add(stroke);
      inserted.add(stroke);
    }
    final index = at ?? current.length;
    entity.data.update(
      (gesture) => gestureStrokesField.write(gesture, [
        ...current.take(index),
        ...inserted,
        ...current.skip(index),
      ]),
    );
  }

  static List<Stroke>? _strokesOf(GestureNode entity) {
    final gesture = entity.data.value;
    return gestureStrokesField.canRead(gesture)
        ? gestureStrokesField.read(gesture)
        : null;
  }

  static String? _freeName(List<Stroke> strokes, String data, String name) {
    if (!Stroke.isValidName(name)) return null;
    var free = name;
    for (var n = 2; Stroke.nameIssue(strokes, data, free) != null; n++) {
      free = '${name}_$n';
    }
    return free;
  }
}
