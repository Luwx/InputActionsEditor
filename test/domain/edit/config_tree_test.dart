// Sequential calls on the same receiver read more clearly than cascades here.
// ignore_for_file: cascade_invocations

import 'package:edit_tree/edit_tree.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/edit_scope.dart';
import 'package:input_actions_editor/domain/edit/edits/action_edits.dart';
import 'package:input_actions_editor/domain/edit/edits/gesture_edits.dart';
import 'package:input_actions_editor/domain/edit/edits/group_edits.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';
import 'package:input_actions_editor/model/mouse_gesture.dart';
import 'package:input_actions_editor/model/speed_settings.dart';
import 'package:input_actions_editor/model/trigger_common.dart';

import '../../helpers/config_fixtures.dart';

ConfigTree _loaded(Config config) => ConfigTree(config, saved: config);

List<String> _level(List<GestureEntry> nodes) => [
  for (final node in nodes) nodeName(node),
];

List<String> _mouseRoot(ConfigTree tree) =>
    _level(tree.root.draft.mouseEntries);

List<String> _children(ConfigTree tree, int group) => _level(
  (tree.root.draft.mouseEntries.firstWhere(
            (node) => node is GestureGroup && node.editId == group,
          )
          as GestureGroup)
      .children,
);

GestureGroupLocation _group(int editId) =>
    GestureGroupLocation(device: DeviceType.mouse, editId: editId);

GestureLocation _gesture(int editId) =>
    GestureLocation(device: DeviceType.mouse, editId: editId);

TriggerAction _command(String command, int editId) => TriggerAction(
  action: CommandAction(command: command),
  editId: editId,
);

List<String> _commands(List<TriggerAction> actions) => [
  for (final action in actions)
    switch (action.action) {
      CommandAction(:final command) => command,
      ActionGroup(:final actions) => '(${_commands(actions).join(' ')})',
      _ => '?',
    },
];

void main() {
  group('groups', () {
    const fixture = Config(
      mouseEntries: [
        GestureEntry.group(
          name: 'G1',
          editId: 901,
          children: [GestureEntry.group(name: 'Inner', editId: 903)],
        ),
        GestureEntry.group(name: 'G2', editId: 902),
        leaf1,
      ],
    );

    test('a new group lands after the last group of its level', () {
      final tree = _loaded(fixture)
        ..addGroup(DeviceType.mouse, const GestureGroup(name: 'G3'));
      expect(_mouseRoot(tree), ['G1', 'G2', 'G3', 'm1']);
    });

    test('a group moves before a sibling or before a gesture', () {
      final tree = _loaded(fixture)..moveGroup(_group(902), beforeKey: 901);
      expect(_mouseRoot(tree), ['G2', 'G1', 'm1']);

      tree.moveGroup(_group(902), beforeKey: 1);
      expect(_mouseRoot(tree), ['G1', 'G2', 'm1']);
    });

    test('a group never lands inside its own subtree', () {
      final tree = _loaded(fixture)
        ..moveGroup(_group(901), beforeKey: 903)
        ..moveGroup(_group(901), newParentKey: 903);
      expect(_mouseRoot(tree), ['G1', 'G2', 'm1']);
      expect(_children(tree, 901), ['Inner']);
    });

    test('a group nests last under another group', () {
      final tree = _loaded(fixture)..moveGroup(_group(902), newParentKey: 901);
      expect(_mouseRoot(tree), ['G1', 'm1']);
      expect(_children(tree, 901), ['Inner', 'G2']);
    });

    test('ungrouping puts the members in the group place', () {
      final tree = _loaded(fixture)..ungroup(_group(901));
      expect(_mouseRoot(tree), ['Inner', 'G2', 'm1']);
    });

    test('deleting a group takes its subtree with it', () {
      final tree = _loaded(fixture)..deleteGroup(_group(901));
      expect(_mouseRoot(tree), ['G2', 'm1']);
      expect(tree.group(_group(903)), isNull);
    });
  });

  group('moving gestures', () {
    const fixture = Config(
      mouseEntries: [
        GestureEntry.group(name: 'G1', editId: 901, children: [leaf1]),
        leaf2,
      ],
    );

    test('a gesture lands before the row that follows its drop', () {
      final tree = _loaded(fixture)
        ..moveGestures(DeviceType.mouse, [2, 1], {2}, 901);
      expect(_children(tree, 901), ['m2', 'm1']);
      expect(_mouseRoot(tree), ['G1']);
    });

    test(
      'dropped before the first row of a group, it lands before the group',
      () {
        final tree = _loaded(fixture)
          ..moveGestures(DeviceType.mouse, [2, 1], {2}, null);
        expect(_mouseRoot(tree), ['m2', 'G1']);
      },
    );

    test('an unknown gesture changes nothing', () {
      final tree = _loaded(fixture)
        ..moveGestures(DeviceType.mouse, [1, 99], {99}, null);
      expect(_mouseRoot(tree), ['G1', 'm2']);
      expect(tree.root.dirty, DirtyMarkState.clean);
    });

    test('a moved gesture keeps its baseline once saved', () {
      final tree = _loaded(fixture)
        ..moveGestures(DeviceType.mouse, [1, 2], {1}, null);
      tree.silently(tree.root.commit);

      expect(tree.gesture(_gesture(1))!.dirty, DirtyMarkState.clean);
      expect(tree.root.dirty, DirtyMarkState.clean);
    });
  });

  group('actions', () {
    final config = Config(
      mouseEntries: [
        GestureEntry.single(
          PressGesture(
            common: TriggerCommon(
              editId: 1,
              actions: [
                _command('a', 10),
                const TriggerAction(
                  action: ActionGroup(
                    actions: [
                      TriggerAction(
                        action: CommandAction(command: 'b'),
                        editId: 12,
                      ),
                    ],
                  ),
                  editId: 11,
                ),
              ],
            ),
          ),
        ),
      ],
    );
    const source = ActionSource.gesture(1);

    List<String> commands(ConfigTree tree) =>
        _commands(tree.gesture(_gesture(1))!.draft.common.actions);

    test('an action goes into a group and the group leaves with it', () {
      final tree = _loaded(config)
        ..addAction(source, _command('c', 13), parentKey: 11);
      expect(commands(tree), ['a', '(b c)']);

      tree.removeActions([11, 12]);
      expect(commands(tree), ['a']);
    });

    test('a duplicate sits after its original under fresh ids', () {
      final tree = _loaded(config)..duplicateActions([11]);
      final actions = tree.gesture(_gesture(1))!.draft.common.actions;

      expect(commands(tree), ['a', '(b)', '(b)']);
      expect(actions[2].editId, isNot(11));
      expect(
        (actions[2].action as ActionGroup).actions.single.editId,
        isNot(12),
      );
    });

    test('actions move into a group and back out', () {
      final tree = _loaded(config)..moveActions(source, [10], newParentKey: 11);
      expect(commands(tree), ['(b a)']);

      tree.moveActions(source, [10], beforeKey: 11);
      expect(commands(tree), ['a', '(b)']);
    });

    test('a group never moves into itself', () {
      final tree = _loaded(config)
        ..moveActions(source, [11], newParentKey: 11)
        ..moveActions(source, [11], beforeKey: 12);
      expect(commands(tree), ['a', '(b)']);
    });

    test('undoing a removal brings the same action back', () {
      final tree = _loaded(config);
      final removed = tree.node<ActionNode>(10);
      tree
        ..edit(() => tree.removeActions([10]))
        ..undo();

      expect(tree.node<ActionNode>(10), same(removed));
      expect(tree.root.dirty, DirtyMarkState.clean);
    });
  });

  group('baseline', () {
    test('a value back at its default reads clean', () {
      final tree = _loaded(const Config(mouseEntries: [leaf1]))
        ..updateCommon(_gesture(1), (c) => c.copyWith(blockEvents: true));
      expect(tree.gesture(_gesture(1))!.dirty, DirtyMarkState.clean);
    });

    test('an edit made while a save is written stays unsaved', () {
      final tree = _loaded(const Config(mouseEntries: [leaf1]));
      tree.updateCommon(_gesture(1), rename('written'));
      final written = tree.root.draft;
      tree.updateCommon(_gesture(1), rename('typed during the write'));

      tree.silently(() => tree.root.takeBaseline(written));

      expect(tree.root.saved, written);
      expect(tree.gesture(_gesture(1))!.dirty, DirtyMarkState.changedFromSaved);
    });

    test('undoing a removal made during a save returns to clean', () {
      final tree = _loaded(const Config(mouseEntries: [leaf1]));
      tree.updateCommon(_gesture(1), rename('written'));
      final written = tree.root.draft;

      tree.edit(() => tree.removeGestures([_gesture(1)]));
      tree.silently(() => tree.root.takeBaseline(written));
      tree.undo();

      expect(tree.root.draft, written);
      expect(tree.root.dirty, DirtyMarkState.clean);
    });

    test('a failed edit rolls back its writes', () {
      final tree = _loaded(const Config(mouseEntries: [leaf1]));
      final before = tree.root.draft;

      expect(
        () => tree.edit(() {
          tree.updateCommon(_gesture(1), rename('partial edit'));
          throw StateError('second step failed');
        }),
        throwsStateError,
      );

      expect(tree.history.canUndo(), isFalse);
      expect(tree.root.draft, before);
    });

    test('an entity removed before a save comes back as new on undo', () {
      final tree = _loaded(const Config(mouseEntries: [leaf1, leaf2]));
      tree.edit(() => tree.removeGestures([_gesture(2)]));
      tree.silently(tree.root.commit);

      tree.undo();

      expect(tree.gesture(_gesture(2))!.dirty, DirtyMarkState.newUnsaved);
    });

    test('settings and gestures undo apart', () {
      final tree = _loaded(const Config(mouseEntries: [leaf1]));
      final speed = speedSettingsField(DeviceType.mouse);
      tree.edit(
        () => tree.root.settings.update((c) => speed.write(c, speed1)),
      );
      tree.edit(() => tree.updateCommon(_gesture(1), rename('x')));

      tree.undo(scope: const SettingsScope());

      expect(tree.root.draft.mouseSpeed, isNull);
      expect(tree.root.draft.mouseGestures.single.common.name, 'x');
    });
  });

  group('settings fields', () {
    test('clearing the last speed value drops the speed settings', () {
      final events = speedField(DeviceType.mouse, speedEvents);
      final config = events.write(const Config(), 4);

      expect(config.mouseSpeed, const SpeedSettings(events: 4));
      expect(events.write(config, null).mouseSpeed, isNull);
    });

    test('a default device rule appears, changes and goes empty', () {
      final grab = defaultDeviceProperty(DeviceType.mouse, grabProperty);
      final created = grab.write(const Config(), true);

      expect(created.deviceRules, hasLength(1));
      expect(grab.read(created), isTrue);
      expect(
        grab.write(created, false).deviceRules.single.properties.grab,
        false,
      );
      expect(grab.write(created, null).deviceRules, isEmpty);
      expect(
        grab.write(const Config(deviceRules: [rule1]), true).deviceRules,
        hasLength(2),
      );
    });
  });
}
