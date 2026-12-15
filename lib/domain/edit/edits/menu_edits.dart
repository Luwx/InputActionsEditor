import 'package:edit_tree/edit_tree.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/action.dart';

extension MenuEdits on ConfigTree {
  /// The items of [location]'s context menu.
  NodeChildren<MenuItemNode>? _menu(ActionLocation location) {
    final menu = action(location);
    return menu?.data.value.action is ContextMenuAction ? menu!.items : null;
  }

  NodeChildren<MenuItemNode>? _submenu(int key) {
    final item = node<MenuItemNode>(key);
    return item?.data.value is SubMenuItem ? item!.items : null;
  }

  /// Inside the submenu [parentKey], otherwise after [afterKey], otherwise
  /// last.
  MenuItemNode? addMenuItem(
    ActionLocation location,
    MenuItem item, {
    int? parentKey,
    int? afterKey,
  }) {
    final menu = _menu(location);
    final after = afterKey == null ? null : node<MenuItemNode>(afterKey);
    final target = parentKey != null
        ? _submenu(parentKey)
        : after?.container ?? menu;
    if (menu == null || target == null) return null;
    final added = MenuItemNode(this, item);
    target.insert([added], after: parentKey == null ? after : null);
    return added;
  }

  void removeMenuItem(int key) => node<MenuItemNode>(key)?.detach();

  /// Before [beforeKey], otherwise last in the submenu [newParentKey],
  /// otherwise last in [location]'s menu.
  void moveMenuItem(
    ActionLocation location,
    int key, {
    int? beforeKey,
    int? newParentKey,
  }) {
    final moved = node<MenuItemNode>(key);
    final before = beforeKey == null ? null : node<MenuItemNode>(beforeKey);
    if (moved == null || (beforeKey != null && before == null)) return;
    final target =
        before?.container ??
        (newParentKey == null ? _menu(location) : _submenu(newParentKey));
    target?.move([moved], before: before);
  }

  void updateMenuItem(int key, MenuItem Function(MenuItem item) transform) =>
      node<MenuItemNode>(key)?.data.update(transform);
}
