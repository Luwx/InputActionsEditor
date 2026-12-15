// Sequential calls on the same receiver read more clearly than cascades here.
// ignore_for_file: cascade_invocations

import 'dart:io';

import 'package:edit_tree/edit_tree.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:input_actions_editor/data/config_decoder.dart';
import 'package:input_actions_editor/domain/edit/config_queries.dart';
import 'package:input_actions_editor/domain/edit/edit_scope.dart';
import 'package:input_actions_editor/domain/edit/edits/gesture_edits.dart';
import 'package:input_actions_editor/domain/edit/edits/group_edits.dart';
import 'package:input_actions_editor/domain/edit/fields.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/device_rule.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/gesture.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';
import 'package:input_actions_editor/model/mouse_gesture.dart';
import 'package:input_actions_editor/model/speed_settings.dart';
import 'package:input_actions_editor/model/trigger_common.dart';
import 'package:input_actions_editor/store/config_controller.dart';

import '../helpers/config_fixtures.dart';
import '../helpers/fake_config_repository.dart';
import '../helpers/seeded_config_controller.dart';

extension on ConfigController {
  void setEmergency(List<String> keys) =>
      setSetting(globalSettingsEmergencyCombinationField, keys);

  void setMouseSpeed(SpeedSettings? speed) =>
      setSetting(speedSettingsField(DeviceType.mouse), speed);

  void addRule(DeviceRule rule) => edit(
    (tree) => tree.root.settings.update(
      (c) => c.copyWith(deviceRules: [...c.deviceRules, rule]),
    ),
  );

  void addMouseGesture(Gesture gesture) =>
      edit((tree) => tree.addGesture(DeviceType.mouse, gesture));

  void updateCommon(
    GestureLocation location,
    TriggerCommon Function(TriggerCommon) update,
  ) => edit((tree) => tree.updateCommon(location, update));

  /// Folds with the next update of the same gesture.
  void setThreshold(GestureLocation location, String value) => edit(
    (tree) => tree.updateCommon(
      location,
      (common) => common.copyWith(threshold: value),
    ),
    slot: location,
  );

  void setThresholdField(GestureLocation location, String value) => setField(
    (tree) => tree.gesture(location)?.data,
    gestureThresholdField,
    value,
  );
}

void main() {
  group('isDirty', () {
    test('starts clean after build', () async {
      final c = seededContainer(const Config());
      await c.read(configControllerProvider.future);
      expect(sessionOf(c).isDirty, isFalse);
    });

    test('becomes dirty after an edit', () async {
      final c = seededContainer(const Config());
      await c.read(configControllerProvider.future);
      notifierOf(c).addMouseGesture(mouse1);
      expect(sessionOf(c).isDirty, isTrue);
    });

    test('returns false when state is still loading', () {
      final c = seededContainer(const Config());
      final loaded = c.read(configControllerProvider);
      if (loaded.isLoading) {
        expect(loaded.value?.isDirty ?? false, isFalse);
      }
    });

    test('add is a no-op when state is null (loading)', () {
      final c = seededContainer(const Config());
      final notifier = notifierOf(c);
      if (c.read(configControllerProvider).isLoading) {
        notifier.addMouseGesture(mouse1); // must not throw
      }
    });
  });

  group('add applies edits to the live document', () {
    test('routes an event onto the emitted config', () async {
      final c = seededContainer(const Config());
      await c.read(configControllerProvider.future);
      notifierOf(c).addRule(rule1);
      expect(configOf(c).deviceRules.single.properties.grab, isTrue);
    });
  });

  group('scoped undo / redo', () {
    test('add records, and scoped undo/redo restores', () async {
      final c = seededContainer(const Config());
      await c.read(configControllerProvider.future);
      final notifier = notifierOf(c)..setMouseSpeed(speed1);

      expect(configOf(c).mouseSpeed?.events, 4);
      expect(notifier.canUndo(scope: const SettingsScope()), isTrue);
      expect(notifier.canUndo(scope: const GesturesScope()), isFalse);

      notifier.undo(scope: const SettingsScope());
      expect(configOf(c).mouseSpeed, isNull);
      expect(notifier.canRedo(scope: const SettingsScope()), isTrue);

      notifier.redo(scope: const SettingsScope());
      expect(configOf(c).mouseSpeed?.events, 4);
    });

    test('one undo brings back what a group value cleared', () async {
      final c = seededContainer(
        decodeConfig('''
mouse:
  gestures:
    - gestures:
        - type: press
          mouse_buttons: [ left ]
'''),
      );
      await c.read(configControllerProvider.future);
      final group = sessionOf(c).draft.mouseEntries.single as GestureGroup;
      List<MouseButtonValue> own() =>
          sessionOf(c).draft.mouseGestures.single.common.mouseButtons;

      notifierOf(c).setField(
        (tree) => tree
            .group(
              GestureGroupLocation(
                device: DeviceType.mouse,
                editId: group.editId!,
              ),
            )
            ?.data,
        gestureGroupMouseButtonsField,
        [MouseButtonValue.right],
      );
      expect(own(), isEmpty);

      notifierOf(c).undo(scope: const GesturesScope());
      expect(own(), [MouseButtonValue.left]);
    });

    test('revert dispatches a saved-value edit', () async {
      final c = seededContainer(const Config(mouseSpeed: speed1));
      await c.read(configControllerProvider.future);
      final notifier = notifierOf(c)..setMouseSpeed(speed2);
      expect(configOf(c).mouseSpeed?.events, 8);

      notifier.revertField(
        (tree) => tree.root.settings,
        speedSettingsField(DeviceType.mouse),
      );
      expect(configOf(c).mouseSpeed?.events, 4);

      notifier.undo();
      expect(configOf(c).mouseSpeed?.events, 8);
    });
  });

  group('settings / gestures partition', () {
    const seed = Config(
      mouseEntries: [GestureEntry.single(mouse1)],
      mouseSpeed: speed1,
    );

    Future<ConfigController> ready(ProviderContainer c) async {
      await c.read(configControllerProvider.future);
      return notifierOf(c);
    }

    test('a settings edit marks only the settings slice dirty', () async {
      final c = seededContainer(seed);
      (await ready(c)).setMouseSpeed(speed2);
      expect(sessionOf(c).settingsDirty.isDirty, isTrue);
      expect(sessionOf(c).gesturesDirty.isDirty, isFalse);
      expect(sessionOf(c).isDirty, isTrue);
    });

    test('a gesture edit marks only the gesture slice dirty', () async {
      final c = seededContainer(seed);
      (await ready(
        c,
      )).updateCommon(at(configOf(c), DeviceType.mouse, 0), rename('renamed'));
      expect(sessionOf(c).gesturesDirty.isDirty, isTrue);
      expect(sessionOf(c).settingsDirty.isDirty, isFalse);
    });

    test('gesture groups count as gesture data, not settings', () async {
      final c = seededContainer(seed);
      (await ready(
        c,
      )).edit((tree) => tree.addGroup(DeviceType.mouse, group1));
      expect(sessionOf(c).gesturesDirty.isDirty, isTrue);
      expect(sessionOf(c).settingsDirty.isDirty, isFalse);
    });

    test('discardSettings reverts settings but keeps gesture edits', () async {
      final c = seededContainer(seed);
      (await ready(c))
        ..setMouseSpeed(speed2)
        ..updateCommon(at(configOf(c), DeviceType.mouse, 0), rename('renamed'))
        ..discardSettings();

      expect(configOf(c).mouseSpeed?.events, 4); // settings restored
      expect(configOf(c).mouseGestures.single.common.name, 'renamed'); // kept
      expect(sessionOf(c).settingsDirty.isDirty, isFalse);
      expect(sessionOf(c).gesturesDirty.isDirty, isTrue);
    });

    test('discardGestures reverts gestures but keeps settings edits', () async {
      final c = seededContainer(seed);
      (await ready(c))
        ..setMouseSpeed(speed2)
        ..updateCommon(at(configOf(c), DeviceType.mouse, 0), rename('renamed'))
        ..discardGestures();

      expect(configOf(c).mouseGestures.single.common.name, 'm1'); // restored
      expect(configOf(c).mouseSpeed?.events, 8); // kept
      expect(sessionOf(c).gesturesDirty.isDirty, isFalse);
      expect(sessionOf(c).settingsDirty.isDirty, isTrue);
    });
  });

  group('saving', () {
    late FakeConfigRepository repository;
    late ProviderContainer container;

    setUp(() async {
      repository = FakeConfigRepository(
        File('test/fixtures/test_config.yaml').readAsStringSync(),
      );
      container = await configTestContainer(repository);
      addTearDown(container.dispose);
      await container.read(configControllerProvider.future);
    });

    ConfigController controller() =>
        container.read(configControllerProvider.notifier);

    EditSession session() => container.read(configControllerProvider).value!;

    test('a failed write reports itself and keeps the draft dirty', () async {
      repository.failWrite = const FileSystemException('read-only file');
      controller().setEmergency(['ctrl', 'alt', 'delete']);

      expect(await controller().save(), isFalse);
      expect(session().isDirty, isTrue);
      expect(
        container.read(configSaveErrorProvider),
        isA<FileSystemException>(),
      );

      repository.failWrite = null;

      expect(await controller().save(), isTrue);
      expect(session().isDirty, isFalse);
      expect(container.read(configSaveErrorProvider), isNull);
    });

    test('saving writes once and does not read the file back', () async {
      final loadsAfterStartup = repository.loads;

      controller().setEmergency(['ctrl', 'alt', 'delete']);
      expect(session().isDirty, isTrue);

      await controller().save();

      expect(session().isDirty, isFalse);
      expect(repository.loads, loadsAfterStartup);
      expect(
        decodeConfig(repository.text).globalSettings.emergencyCombination,
        ['ctrl', 'alt', 'delete'],
      );
    });

    test('the written text becomes the merge base for the next save', () async {
      controller().setEmergency(['ctrl', 'alt', 'delete']);
      await controller().save();
      final afterFirst = repository.text;

      controller().setEmergency(['meta', 'escape']);
      await controller().save();

      expect(repository.mergeBases.last, afterFirst);
      expect(
        decodeConfig(repository.text).globalSettings.emergencyCombination,
        ['meta', 'escape'],
      );
      // Comments and unmodelled keys still ride along on the second write.
      expect(repository.text, contains('my_custom_extension'));
      expect(
        repository.text,
        contains('# Comprehensive InputActions config fixture'),
      );
    });

    test(
      'the saved baseline matches what a reader of the file would see',
      () async {
        controller().setEmergency(['ctrl', 'alt', 'delete']);
        await controller().save();

        final saved = session().saved!;
        final fromDisk = preserveNodeIds(
          from: saved,
          to: decodeConfig(repository.text),
        );
        expect(fromDisk, saved);
      },
    );

    test('undo still reaches edits made before the save', () async {
      controller().setEmergency(['ctrl', 'alt', 'delete']);
      await controller().save();

      controller().undo();

      expect(session().draft.globalSettings.emergencyCombination, [
        'backspace',
        'enter',
        'space',
      ]);
      expect(session().isDirty, isTrue);
    });
  });

  group('settings scope', () {
    const source = '''
  autoreload: false
  mouse:
    gestures:
      - type: press
        _extra:
          name: first
        threshold: 1
  ''';

    late FakeConfigRepository repository;
    late ProviderContainer container;

    setUp(() async {
      repository = FakeConfigRepository(source);
      container = await configTestContainer(repository);
      addTearDown(container.dispose);
      await container.read(configControllerProvider.future);
    });

    ConfigController controller() =>
        container.read(configControllerProvider.notifier);

    EditSession session() => container.read(configControllerProvider).value!;

    GestureLocation gestureLocation() =>
        gestureLocationAt(session().draft, DeviceType.mouse, 0)!;

    test('committing settings leaves gesture edits unsaved', () async {
      controller()
        ..setThresholdField(gestureLocation(), '42')
        ..setEmergency(['ctrl', 'alt']);

      await controller().saveSettings();

      final onDisk = decodeConfig(repository.text);
      expect(onDisk.globalSettings.emergencyCombination, ['ctrl', 'alt']);
      expect(onDisk.mouseGestures[0].common.threshold, '1');

      expect(session().draft.mouseGestures[0].common.threshold, '42');
      expect(session().gesturesDirty.isDirty, isTrue);
      expect(session().settingsDirty.isDirty, isFalse);
    });

    test('discarding settings leaves gesture edits alone', () async {
      controller()
        ..setThresholdField(gestureLocation(), '42')
        ..setEmergency(['ctrl', 'alt'])
        ..discardSettings();

      expect(session().draft.globalSettings.emergencyCombination, isNull);
      expect(session().draft.mouseGestures[0].common.threshold, '42');
    });

    test('undo in the settings scope never reaches a gesture edit', () async {
      controller()
        ..setEmergency(['ctrl', 'alt'])
        ..setThresholdField(gestureLocation(), '42')
        ..undo(scope: const SettingsScope());

      expect(session().draft.mouseGestures[0].common.threshold, '42');
      expect(session().draft.globalSettings.emergencyCombination, isNull);
      expect(controller().canUndo(scope: const SettingsScope()), isFalse);
    });
  });

  group('scoped undo', () {
    group('scoped gesture undo', () {
      ProviderContainer makeContainer(Config seed) {
        final container = ProviderContainer(
          overrides: [
            configControllerProvider.overrideWith(() => SeededController(seed)),
          ],
        );
        addTearDown(container.dispose);
        return container;
      }

      String? thresholdAt(ProviderContainer c, int i) => c
          .read(configControllerProvider)
          .value!
          .draft
          .mouseGestures[i]
          .common
          .threshold;

      GestureLocation locAt(ProviderContainer c, int i) => gestureLocationAt(
        c.read(configControllerProvider).requireValue.draft,
        DeviceType.mouse,
        i,
      )!;

      const seed = Config(
        mouseEntries: [
          GestureEntry.single(
            PressGesture(common: TriggerCommon(threshold: '1')),
          ),
          GestureEntry.single(
            PressGesture(common: TriggerCommon(threshold: '2')),
          ),
        ],
      );

      test('scoped undo restores and redo reapplies a gesture edit', () async {
        final c = makeContainer(seed);
        await c.read(configControllerProvider.future);
        final notifier = c.read(configControllerProvider.notifier)
          ..coalesceEnabled = false;
        final loc = locAt(c, 0);

        notifier.setThreshold(loc, '99');
        expect(thresholdAt(c, 0), '99');

        notifier.undo(scope: const GesturesScope());
        expect(thresholdAt(c, 0), '1');

        notifier.redo(scope: const GesturesScope());
        expect(thresholdAt(c, 0), '99');
      });

      test('the gestures scope does not see a settings step', () async {
        final c = makeContainer(seed);
        await c.read(configControllerProvider.future);
        final notifier = c.read(configControllerProvider.notifier)
          ..coalesceEnabled = false;

        notifier.setEmergency(['ctrl']);

        expect(notifier.canUndo(scope: const SettingsScope()), isTrue);
        expect(notifier.canUndo(scope: const GesturesScope()), isFalse);
      });

      test('a scopeless undo takes the newest step of any scope', () async {
        final c = makeContainer(seed);
        await c.read(configControllerProvider.future);
        final notifier = c.read(configControllerProvider.notifier)
          ..coalesceEnabled = false;
        final loc = locAt(c, 0);
        final loc1 = locAt(c, 1);

        notifier
          ..setThreshold(loc, '99')
          ..setThreshold(loc1, '88')
          ..undo();

        expect(thresholdAt(c, 1), '2');
        expect(thresholdAt(c, 0), '99');

        notifier.undo();
        expect(thresholdAt(c, 0), '1');
        expect(notifier.canUndo(), isFalse);
      });

      test(
        'a scopeless undo leaves nothing stale in the scope it took from',
        () async {
          final c = makeContainer(seed);
          await c.read(configControllerProvider.future);
          final notifier = c.read(configControllerProvider.notifier)
            ..coalesceEnabled = false;
          final loc = locAt(c, 0);

          notifier
            ..setThreshold(loc, '99')
            ..undo();

          expect(notifier.canUndo(scope: const GesturesScope()), isFalse);
          expect(notifier.canRedo(scope: const GesturesScope()), isTrue);

          notifier.redo(scope: const GesturesScope());
          expect(thresholdAt(c, 0), '99');
        },
      );

      test(
        'undoing a gesture step leaves a newer settings step alone',
        () async {
          final c = makeContainer(seed);
          await c.read(configControllerProvider.future);
          final notifier = c.read(configControllerProvider.notifier)
            ..coalesceEnabled = false;
          final loc = locAt(c, 0);

          notifier
            ..setThreshold(loc, '99')
            ..setEmergency(['ctrl']);

          final settings = c
              .read(configControllerProvider)
              .requireValue
              .draft
              .globalSettings;
          expect(settings.emergencyCombination, ['ctrl']);

          notifier.undo(scope: const GesturesScope());

          expect(thresholdAt(c, 0), '1');
          expect(
            c
                .read(configControllerProvider)
                .requireValue
                .draft
                .globalSettings
                .emergencyCombination,
            ['ctrl'],
          );
        },
      );

      test(
        'undoing a device rule step leaves newer gesture edits alone',
        () async {
          final c = makeContainer(seed);
          await c.read(configControllerProvider.future);
          final notifier = c.read(configControllerProvider.notifier)
            ..coalesceEnabled = false;
          final loc = locAt(c, 0);

          notifier
            ..addRule(const DeviceRule())
            ..setThreshold(loc, '99')
            ..undo(scope: const SettingsScope());

          expect(thresholdAt(c, 0), '99');
          expect(
            c.read(configControllerProvider).requireValue.draft.deviceRules,
            isEmpty,
          );
        },
      );

      test('rapid edits to the same gesture coalesce into one step', () async {
        final c = makeContainer(seed);
        await c.read(configControllerProvider.future);
        var t = DateTime(2020);
        final notifier = c.read(configControllerProvider.notifier)
          ..coalesceWindow = const Duration(milliseconds: 500)
          ..clock = () => t;
        final loc = locAt(c, 0);

        notifier.setThreshold(loc, 'a');
        t = t.add(const Duration(milliseconds: 100));
        notifier.setThreshold(loc, 'b');
        t = t.add(const Duration(milliseconds: 100));
        notifier.setThreshold(loc, 'c');
        expect(thresholdAt(c, 0), 'c');

        // One undo jumps the whole burst back to the pre-burst value.
        notifier.undo(scope: const GesturesScope());
        expect(thresholdAt(c, 0), '1');
        expect(notifier.canUndo(scope: const GesturesScope()), isFalse);

        // One redo replays the latest value.
        notifier.redo(scope: const GesturesScope());
        expect(thresholdAt(c, 0), 'c');
      });

      test('edits outside the window are distinct steps', () async {
        final c = makeContainer(seed);
        await c.read(configControllerProvider.future);
        var t = DateTime(2020);
        final notifier = c.read(configControllerProvider.notifier)
          ..coalesceWindow = const Duration(milliseconds: 500)
          ..clock = () => t;
        final loc = locAt(c, 0);

        notifier.setThreshold(loc, 'a');
        t = t.add(const Duration(seconds: 1));
        notifier.setThreshold(loc, 'b');

        notifier.undo(scope: const GesturesScope());
        expect(thresholdAt(c, 0), 'a');
        notifier.undo(scope: const GesturesScope());
        expect(thresholdAt(c, 0), '1');
      });

      test(
        'a burst tagged with one editor source folds into one step',
        () async {
          final c = makeContainer(seed);
          await c.read(configControllerProvider.future);
          var t = DateTime(2020);
          final notifier = c.read(configControllerProvider.notifier)
            ..coalesceWindow = const Duration(milliseconds: 500)
            ..clock = () => t;
          final loc = locAt(c, 0);

          for (final value in ['a', 'b', 'c']) {
            notifier.tagEdits(
              'row-1',
              () => notifier.setThresholdField(loc, value),
            );
            t = t.add(const Duration(milliseconds: 100));
          }
          expect(thresholdAt(c, 0), 'c');

          notifier.undo(scope: const GesturesScope());
          expect(thresholdAt(c, 0), '1');
          expect(notifier.canUndo(scope: const GesturesScope()), isFalse);
        },
      );

      test('bursts from different editor sources stay separate', () async {
        final c = makeContainer(seed);
        await c.read(configControllerProvider.future);
        var t = DateTime(2020);
        final notifier = c.read(configControllerProvider.notifier)
          ..coalesceWindow = const Duration(milliseconds: 500)
          ..clock = () => t;
        final loc = locAt(c, 0);

        notifier.tagEdits(
          'row-1',
          () => notifier.setThresholdField(loc, 'a'),
        );
        t = t.add(const Duration(milliseconds: 100));
        notifier.tagEdits(
          'row-2',
          () => notifier.setThresholdField(loc, 'b'),
        );

        notifier.undo(scope: const GesturesScope());
        expect(thresholdAt(c, 0), 'a');
        notifier.undo(scope: const GesturesScope());
        expect(thresholdAt(c, 0), '1');
      });

      test('the innermost source names the editor of a nested tag', () async {
        final c = makeContainer(seed);
        await c.read(configControllerProvider.future);
        var t = DateTime(2020);
        final notifier = c.read(configControllerProvider.notifier)
          ..coalesceWindow = const Duration(milliseconds: 500)
          ..clock = () => t;
        final loc = locAt(c, 0);

        // A row edit bubbling up through its parent group.
        void edit(String row, String value) => notifier.tagEdits(
          row,
          () => notifier.tagEdits(
            'group',
            () => notifier.setThresholdField(loc, value),
          ),
        );

        edit('row-1', 'a');
        t = t.add(const Duration(milliseconds: 100));
        edit('row-2', 'b');

        notifier.undo(scope: const GesturesScope());
        expect(thresholdAt(c, 0), 'a');
      });

      test('untagged field edits are one step each', () async {
        final c = makeContainer(seed);
        await c.read(configControllerProvider.future);
        final notifier = c.read(configControllerProvider.notifier);
        final loc = locAt(c, 0);

        notifier.setThresholdField(loc, 'a');
        notifier.setThresholdField(loc, 'b');

        notifier.undo(scope: const GesturesScope());
        expect(thresholdAt(c, 0), 'a');
      });

      test('a gesture edit undoes correctly after a later reorder', () async {
        // Edit gesture 1, then reorder it to the front — both on the global
        // stack. The inverse is a whole-document restore, so undo is correct
        // regardless of where the gesture moved (index-resistant).
        final c = makeContainer(seed);
        await c.read(configControllerProvider.future);
        final notifier = c.read(configControllerProvider.notifier)
          ..coalesceEnabled = false;

        final first = locAt(c, 0).editId;
        final second = locAt(c, 1).editId;
        notifier.setThreshold(locAt(c, 1), '99');
        notifier.edit(
          (tree) => tree.moveGestures(
            DeviceType.mouse,
            [second, first],
            {
              second,
            },
            null,
          ),
        );
        expect(thresholdAt(c, 0), '99');

        notifier.undo(); // undo reorder
        expect(thresholdAt(c, 1), '99');
        notifier.undo(); // undo the edit
        expect(thresholdAt(c, 1), '2');
      });

      test('undoing back to the saved state clears dirty', () async {
        final c = makeContainer(seed);
        await c.read(configControllerProvider.future);
        final notifier = c.read(configControllerProvider.notifier)
          ..coalesceEnabled = false;

        final loc = locAt(c, 0);
        bool isDirty() => c.read(configControllerProvider).value!.isDirty;
        expect(isDirty(), isFalse);
        notifier.setThreshold(loc, '99');
        expect(isDirty(), isTrue);

        notifier.undo(scope: const GesturesScope());
        expect(isDirty(), isFalse);
      });
    });
  });
}
