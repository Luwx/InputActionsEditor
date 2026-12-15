import 'package:input_actions_editor/model/config.dart';

/// [onto] with its gesture trees replaced by [from]'s. The gesture slice is
/// every per-device tree; the settings slice is everything else.
Config withGestureSliceFrom(Config onto, Config from) => onto.copyWith(
  mouseEntries: from.mouseEntries,
  keyboardEntries: from.keyboardEntries,
  pointerEntries: from.pointerEntries,
  touchpadEntries: from.touchpadEntries,
  touchscreenEntries: from.touchscreenEntries,
);
