import 'package:collection/collection.dart';

/// How a value, entity or list stands against the saved baseline.
enum DirtyMarkState { clean, newUnsaved, changedFromSaved }

extension DirtyMarkStateX on DirtyMarkState {
  bool get isDirty => this != DirtyMarkState.clean;

  bool get canRevert => this == DirtyMarkState.changedFromSaved;
}

extension DirtyMarkStates on Iterable<DirtyMarkState> {
  /// Changed when any is, otherwise new when any is.
  DirtyMarkState get combined => contains(DirtyMarkState.changedFromSaved)
      ? DirtyMarkState.changedFromSaved
      : contains(DirtyMarkState.newUnsaved)
      ? DirtyMarkState.newUnsaved
      : DirtyMarkState.clean;
}

const _equality = DeepCollectionEquality();

bool deepEquals(Object? a, Object? b) => _equality.equals(a, b);
