import 'package:equatable/equatable.dart';
import 'package:input_actions_editor/model/enums.dart';

final class GestureLocation extends Equatable {
  const GestureLocation({required this.device, required this.editId});

  final DeviceType device;
  final int editId;

  @override
  List<Object?> get props => [device, editId];
}

final class GestureGroupLocation extends Equatable {
  const GestureGroupLocation({required this.device, required this.editId});

  final DeviceType device;
  final int editId;

  @override
  List<Object?> get props => [device, editId];
}

final class MenuItemLocation extends Equatable {
  const MenuItemLocation({required this.itemId});

  final int itemId;

  @override
  List<Object?> get props => [itemId];
}

final class ActionLocation extends Equatable {
  const ActionLocation({required this.editId});

  final int editId;

  @override
  List<Object?> get props => [editId];
}

sealed class ActionSource extends Equatable {
  const ActionSource(this.parentId);

  const factory ActionSource.gesture(int parentId) = GestureActions;

  const factory ActionSource.menuItem(int parentId) = MenuItemActions;

  final int parentId;

  @override
  List<Object?> get props => [parentId];
}

final class GestureActions extends ActionSource {
  const GestureActions(super.parentId);
}

final class MenuItemActions extends ActionSource {
  const MenuItemActions(super.parentId);
}

final class DeviceRuleLocation extends Equatable {
  const DeviceRuleLocation({required this.deviceRuleIndex});

  final int deviceRuleIndex;

  @override
  List<Object?> get props => [deviceRuleIndex];
}
