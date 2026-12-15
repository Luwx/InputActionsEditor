import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:input_actions_editor/domain/edit/config_queries.dart';
import 'package:input_actions_editor/domain/edit/edit_scope.dart';
import 'package:input_actions_editor/domain/edit/edits/action_edits.dart';
import 'package:input_actions_editor/domain/edit/edits/gesture_edits.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';
import 'package:input_actions_editor/model/mouse_gesture.dart';
import 'package:input_actions_editor/model/trigger_common.dart';
import 'package:input_actions_editor/store/config_controller.dart';
import 'package:input_actions_editor/store/edit_reveal_provider.dart';

import '../helpers/seeded_config_controller.dart';

extension on ConfigController {
  void setThreshold(GestureLocation location, String value) => edit(
    (tree) => tree.updateCommon(
      location,
      (common) => common.copyWith(threshold: value),
    ),
  );

  void setCommand(ActionLocation location, String command) => setField(
    (tree) => tree.action(location)?.data,
    actionCommandField,
    command,
  );

  void addAction(GestureLocation location, TriggerAction action) => edit(
    (tree) => tree.addAction(ActionSource.gesture(location.editId), action),
  );
}

void main() {
  const seed = Config(
    mouseEntries: [
      GestureEntry.single(PressGesture(common: TriggerCommon(threshold: '1'))),
      GestureEntry.single(
        PressGesture(
          common: TriggerCommon(
            threshold: '2',
            actions: [
              TriggerAction(action: CommandAction(command: 'first')),
              TriggerAction(action: CommandAction(command: 'second')),
            ],
          ),
        ),
      ),
    ],
  );

  late ProviderContainer container;

  setUp(() async {
    container = ProviderContainer(
      overrides: [
        configControllerProvider.overrideWith(() => SeededController(seed)),
      ],
    );
    addTearDown(container.dispose);
    await container.read(configControllerProvider.future);
  });

  ConfigController controller() =>
      container.read(configControllerProvider.notifier);

  Config draft() => container.read(configControllerProvider).requireValue.draft;

  GestureLocation locationAt(int index) =>
      gestureLocationAt(draft(), DeviceType.mouse, index)!;

  EditReveal? reveal() => container.read(editRevealProvider);

  test('undoing a gesture edit points at that gesture', () {
    final location = locationAt(1);
    controller()
      ..coalesceEnabled = false
      ..setThreshold(location, '99')
      ..undo(scope: const GesturesScope());

    expect(reveal()?.gesture, location);
    expect(reveal()?.actionEditId, isNull);
  });

  test('undoing an action edit points at the action inside its gesture', () {
    final location = locationAt(1);
    final action = gestureAt(draft(), location)!.common.actions.last;

    controller()
      ..coalesceEnabled = false
      ..setCommand(
        ActionLocation(editId: action.editId!),
        'changed',
      )
      ..undo(scope: const GesturesScope());

    expect(reveal()?.gesture, location);
    expect(reveal()?.actionEditId, action.editId);
  });

  test('redoing points at the same place, with a fresh ticket', () {
    final location = locationAt(0);
    controller()
      ..coalesceEnabled = false
      ..setThreshold(location, '77')
      ..undo(scope: const GesturesScope());
    final afterUndo = reveal()!;

    controller().redo(scope: const GesturesScope());

    expect(reveal()!.gesture, afterUndo.gesture);
    expect(reveal()!.ticket, greaterThan(afterUndo.ticket));
  });

  test('undoing a removal points at the gesture that comes back', () {
    final location = locationAt(0);
    controller()
      ..coalesceEnabled = false
      ..edit((tree) => tree.removeGestures([location]))
      ..undo(scope: const GesturesScope());

    expect(reveal()?.gesture, location);
  });

  test('undoing an addition has nothing to point at', () {
    controller()
      ..coalesceEnabled = false
      ..edit(
        (tree) => tree.addGesture(
          DeviceType.mouse,
          const PressGesture(common: TriggerCommon(threshold: '3')),
        ),
      )
      ..undo(scope: const GesturesScope());

    expect(reveal(), isNull);
  });

  test('replaying a step onto a vanished action changes nothing', () {
    final location = locationAt(1);
    final action = gestureAt(draft(), location)!.common.actions.last;
    final target = ActionLocation(editId: action.editId!);

    controller()
      ..coalesceEnabled = false
      ..edit((tree) => tree.removeGestures([location]));
    final before = draft();

    // The gesture, and with it the action, is gone; the step must not throw.
    controller().setCommand(target, 'changed');
    expect(draft(), before);
  });

  test('redoing an add keeps the id later steps address it by', () {
    final location = locationAt(0);
    final notifier = controller()..coalesceEnabled = false;

    const target = ActionLocation(editId: 7001);
    notifier
      ..addAction(
        location,
        const TriggerAction(
          action: CommandAction(command: 'new'),
          editId: 7001,
        ),
      )
      ..setCommand(target, 'edited')
      ..undo(scope: const GesturesScope())
      ..undo(scope: const GesturesScope())
      ..redo(scope: const GesturesScope())
      ..redo(scope: const GesturesScope());

    final action = container.read(configSessionProvider).action(target);
    expect(action, isNotNull);
    expect((action!.action as CommandAction).command, 'edited');
  });

  test('a change inside a group points at the action, not the group', () {
    const groupId = 8001;
    const childId = 8002;
    final location = locationAt(0);
    final notifier = controller()..coalesceEnabled = false;

    const target = ActionLocation(editId: childId);

    notifier
      ..addAction(
        location,
        const TriggerAction(
          action: ActionGroup(
            actions: [
              TriggerAction(
                action: CommandAction(command: 'inner'),
                editId: childId,
              ),
            ],
          ),
          editId: groupId,
        ),
      )
      ..setField((tree) => tree.action(target)?.data, actionLimitField, 5)
      ..undo(scope: const GesturesScope());

    expect(reveal()?.actionEditId, childId);
  });

  test('undoing a group edit points at that group', () async {
    final container = ProviderContainer(
      overrides: [
        configControllerProvider.overrideWith(
          () => SeededController(
            const Config(
              mouseEntries: [
                GestureEntry.group(
                  name: 'G1',
                  editId: 901,
                  children: [
                    GestureEntry.single(PressGesture(common: TriggerCommon())),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(configControllerProvider.future);

    const location = GestureGroupLocation(
      device: DeviceType.mouse,
      editId: 901,
    );
    container.read(configControllerProvider.notifier)
      ..coalesceEnabled = false
      ..setField(
        (tree) => tree.group(location)?.data,
        gestureGroupThresholdField,
        '42',
      )
      ..undo(scope: const GesturesScope());

    final reveal = container.read(editRevealProvider);
    expect(reveal?.group, location);
    expect(reveal?.gesture, isNull);
    expect(
      reveal!.changed(location.editId, [gestureGroupThresholdField]),
      isTrue,
    );
  });
}
