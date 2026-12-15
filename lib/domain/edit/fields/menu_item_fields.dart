import 'package:edit_tree/edit_tree.dart';
import 'package:input_actions_editor/model/action.dart';

typedef MenuItemField<T> = Field<MenuItem, T>;

MenuItemField<T> _menuItemCase<C extends MenuItem, T>(
  T? Function(C item) get,
  C Function(C item, T value) set, {
  TextAdapter<T>? adapter,
}) => Field(
  get: (item) => get(item as C),
  set: (item, value) => set(item as C, value),
  test: (item) => item is C,
  adapter: adapter,
);

final MenuItemField<String> menuItemTextField =
    _menuItemCase<ActionMenuItem, String>(
      (i) => i.text,
      (i, v) => i.copyWith(text: v),
    );

final MenuItemField<String?> menuItemIconField =
    _menuItemCase<ActionMenuItem, String?>(
      (i) => i.icon,
      (i, v) => i.copyWith(icon: v),
      adapter: TextAdapter.nullableText(),
    );

final MenuItemField<String> menuItemSubMenuTextField =
    _menuItemCase<SubMenuItem, String>(
      (i) => i.text,
      (i, v) => i.copyWith(text: v),
    );

final MenuItemField<String?> menuItemSubMenuIconField =
    _menuItemCase<SubMenuItem, String?>(
      (i) => i.icon,
      (i, v) => i.copyWith(icon: v),
      adapter: TextAdapter.nullableText(),
    );

final MenuItemField<String> menuItemSectionTextField =
    _menuItemCase<SectionMenuItem, String>(
      (i) => i.text,
      (i, v) => i.copyWith(text: v),
    );
