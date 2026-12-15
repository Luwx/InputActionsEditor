import 'package:meta/meta.dart';

/// Which undo stack an edit belongs to; settings and gestures undo apart.
@immutable
sealed class EditScope {
  const EditScope();

  const factory EditScope.gestures() = GesturesScope;

  const factory EditScope.settings() = SettingsScope;
}

@immutable
final class GesturesScope extends EditScope {
  const GesturesScope();

  @override
  bool operator ==(Object other) => other is GesturesScope;

  @override
  int get hashCode => (GesturesScope).hashCode;
}

@immutable
final class SettingsScope extends EditScope {
  const SettingsScope();

  @override
  bool operator ==(Object other) => other is SettingsScope;

  @override
  int get hashCode => (SettingsScope).hashCode;
}
