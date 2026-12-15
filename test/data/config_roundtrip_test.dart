import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:input_actions_editor/data/config_decoder.dart';
import 'package:input_actions_editor/data/config_encoder.dart';
import 'package:input_actions_editor/data/yaml/yaml_helpers.dart';
import 'package:input_actions_editor/domain/inheritance/group_inheritance.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/condition.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/device_rule.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/finger_range.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';
import 'package:input_actions_editor/model/global_settings.dart';
import 'package:input_actions_editor/model/keyboard_gesture.dart';
import 'package:input_actions_editor/model/mouse_gesture.dart';
import 'package:input_actions_editor/model/pointer_gesture.dart';
import 'package:input_actions_editor/model/speed_settings.dart';
import 'package:input_actions_editor/model/stroke.dart';
import 'package:input_actions_editor/model/touchpad_gesture.dart';
import 'package:input_actions_editor/model/touchscreen_gesture.dart';
import 'package:input_actions_editor/model/trigger_common.dart';
import 'package:yaml/yaml.dart';

void main() {
  test('a trigger keeps its own raw key when its group sets it too', () {
    const source = '''
mouse:
  gestures:
    - custom: 1
      gestures:
        - type: swipe
          direction: down
          custom: 2
        - type: swipe
          direction: up
''';
    final config = decodeConfig(source);
    for (final original in [source, '']) {
      final saved = loadYaml(encodeConfig(config, original)) as YamlMap;
      final group = (saved['mouse']['gestures'] as YamlList).single as YamlMap;
      final triggers = group['gestures'] as YamlList;
      expect(group['custom'], 1);
      expect(triggers[0]['custom'], 2);
      expect((triggers[1] as YamlMap).containsKey('custom'), isFalse);
    }
  });

  test('a typed key wins over a raw copy of it', () {
    final gesture = decodeConfig('''
mouse:
  gestures:
    - type: swipe
      direction: down
      threshold: '10'
''').mouseGestures.single;
    final edited = gesture.withCommon(
      gesture.common.copyWith(
        threshold: '20',
        extra: {'threshold': '10', 'direction': 'up', 'custom': 1},
      ),
    );
    final config = Config(mouseEntries: [GestureEntry.single(edited)]);
    for (final original in ['', encodeConfig(config, '')]) {
      final saved = loadYaml(encodeConfig(config, original)) as YamlMap;
      final map = (saved['mouse']['gestures'] as YamlList).single as YamlMap;
      expect(map['threshold'], '20');
      expect(map['direction'], 'down');
      expect(map['custom'], 1);
      expect(map.keys.first, 'type');
    }
    final copied = mouseGestureToMap(edited);
    expect(copied['threshold'], '20');
    expect(copied['direction'], 'down');
  });

  test('unknown trigger keys and action events survive save and copy', () {
    const source = '''
mouse:
  gestures:
    - type: swipe
      direction: down
      mouse_buttons: [right]
      motion_timeout: 100
      experimental: {steps: [true, '100', null]}
      actions:
        - on: end
          input:
            - keyboard: [e]
        - on: motion_timeout
          input:
            - keyboard: [m]
    - type: stroke
      strokes: 'LwAAMDRkZAA='
      motion_timeout: 200
      actions:
        - on: motion_timeout
          input:
            - keyboard: [m]
''';
    final config = decodeConfig(source);
    for (final original in [source, '']) {
      final doc = loadYaml(encodeConfig(config, original)) as YamlMap;
      final gestures = doc['mouse']['gestures'] as YamlList;
      expect(gestures[0]['motion_timeout'], 100);
      expect(gestures[0]['experimental'], {
        'steps': [true, '100', null],
      });
      expect(gestures[1]['motion_timeout'], 200);
      expect(gestures[1]['actions'][0]['on'], 'motion_timeout');
      expect(gestures[0]['actions'][0]['on'], 'end');
      final action = gestures[0]['actions'][1] as YamlMap;
      expect(action['on'], 'motion_timeout');
      expect(action['input'], [
        {
          'keyboard': ['m'],
        },
      ]);
    }

    final actions = config.mouseGestures.first.common.actions;
    final copied = decodeActionsYaml(encodeActionsYaml(actions));
    expect(copied, actions);
    final doc = loadYaml(encodeActionsYaml(actions)) as YamlMap;
    expect(doc['actions'][1]['on'], 'motion_timeout');
  });

  group('input items', () {
    const source = '''
keyboard:
  gestures:
    - type: shortcut
      shortcut: [ leftctrl ]
      actions:
        - input:
            - keyboard: [ leftctrl+n ]
            - mouse: [ left, move_by 10 10 ]
            - mouse: [ move_by_delta, move_by_delta 0.5 ]
            - mouse: [ move_to 0 0, wheel 0 -1 ]
            - keyboard: [ text: aaaaaa ]
            - keyboard:
                - text:
                    command: date
            - mouse: [ teleport 1 2 3 ]
''';

    test('decoding and re-encoding rewrites none of the items', () {
      expect(encodeConfig(decodeConfig(source), source), startsWith(source));
    });

    test('the model survives a round-trip', () {
      final config1 = decodeConfig(source);
      final config2 = decodeConfig(encodeConfig(config1, source));

      expect(config2, config1);
    });
  });

  group('touch press alias', () {
    for (final device in ['touchpad', 'touchscreen']) {
      test('$device press loads as hold and saves as hold', () {
        final source =
            '''
$device:
  gestures:
    - type: press
      fingers: 3
      actions:
        - command: konsole
''';
        final config = decodeConfig(source);
        expect(
          device == 'touchpad'
              ? config.touchpadGestures
              : config.touchscreenGestures,
          [
            if (device == 'touchpad')
              isA<TouchpadHoldGesture>()
            else
              isA<TouchscreenHoldGesture>(),
          ],
        );

        final saved = encodeConfig(config, source);
        expect(saved, contains('type: hold'));
        expect(saved, isNot(contains('type: press')));
        expect(decodeConfig(saved), config);
      });
    }
  });

  group('fixture round-trip (decode -> encode -> decode)', () {
    late final fixture = File(
      'test/fixtures/test_config.yaml',
    ).readAsStringSync();

    test('model is stable across a full round-trip', () {
      final config1 = decodeConfig(fixture);
      final yaml1 = encodeConfig(config1, fixture);
      final config2 = decodeConfig(yaml1);

      expect(config2, config1);
    });

    test('encoding reaches a textual fixed point', () {
      final config1 = decodeConfig(fixture);
      final yaml1 = encodeConfig(config1, fixture);
      final config2 = decodeConfig(yaml1);
      final yaml2 = encodeConfig(config2, yaml1);

      expect(yaml2, yaml1);
    });

    test('unknown top-level keys and comments survive a round-trip', () {
      final config1 = decodeConfig(fixture);
      final yaml1 = encodeConfig(config1, fixture);

      expect(yaml1, contains('my_custom_extension'));
      expect(yaml1, contains('foo: bar'));
      // Comments from the original document are preserved.
      expect(yaml1, contains('# Comprehensive InputActions config fixture'));

      final config2 = decodeConfig(yaml1);
      expect(
        config2.extra['my_custom_extension'],
        config1.extra['my_custom_extension'],
      );
    });
  });

  group('programmatic round-trip (build -> encode -> decode)', () {
    test('a hand-built config survives encode + decode', () {
      const config = Config(
        mouseEntries: [
          GestureEntry.single(
            StrokeGesture(
              common: TriggerCommon(
                name: 'Stroke',
                mouseButtons: [
                  MouseButtonValue.right,
                ],
              ),
              strokes: [Stroke('AAA==')],
            ),
          ),
          GestureEntry.single(
            SwipeGesture(
              common: TriggerCommon(
                name: 'Swipe',
                conditions: VariableCondition(
                  variable: ConditionVariableRef.known('keyboard_modifiers'),
                  operator: ConditionOperator.equals,
                  value: ConditionValue.flags(['meta']),
                ),
                actions: [
                  TriggerAction(
                    on: TriggerOn.begin,
                    action: InputAction(
                      entries: [
                        InputEntry(
                          device: InputDevice.keyboard,
                          tokens: [
                            InputToken.combo(['leftctrl', 'home']),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              mode: SwipeDirectionMode(direction: SwipeDirection.up),
              motion: MotionCommon(speed: TriggerSpeed.fast, lockPointer: true),
            ),
          ),
        ],
        keyboardEntries: [
          GestureEntry.single(
            ShortcutGesture(
              common: TriggerCommon(
                name: 'Copy',
                actions: [
                  TriggerAction(
                    action: CommandAction(command: 'echo copy', wait: true),
                  ),
                ],
              ),
              keys: ['leftctrl', 'c'],
            ),
          ),
        ],
        pointerEntries: [
          GestureEntry.single(
            HoverGesture(common: TriggerCommon(name: 'Hover')),
          ),
        ],
        touchpadEntries: [
          GestureEntry.single(
            TouchpadPinchGesture(
              common: TriggerCommon(
                actions: [
                  TriggerAction(
                    action: PlasmaShortcutAction(
                      component: 'kwin',
                      shortcut: 'Window Close',
                    ),
                  ),
                ],
              ),
              fingers: FingerRange(min: 2, max: 2),
              direction: PinchDirection.inward,
            ),
          ),
          GestureEntry.single(
            TouchpadTapGesture(
              common: TriggerCommon(),
              fingers: FingerRange(min: 3, max: 3),
            ),
          ),
        ],
        touchscreenEntries: [
          GestureEntry.single(
            TouchscreenSwipeGesture(
              common: TriggerCommon(
                actions: [
                  TriggerAction(action: SleepAction(milliseconds: 200)),
                ],
              ),
              fingers: FingerRange(min: 2, max: 2),
              mode: SwipeDirectionMode(direction: SwipeDirection.left),
            ),
          ),
        ],
        deviceRules: [
          DeviceRule(
            conditions: VariableCondition(
              variable: ConditionVariableRef.known('mouse'),
              operator: ConditionOperator.equals,
              value: ConditionValue.boolean(true),
            ),
            properties: DeviceRuleProperties(grab: true, clickTimeout: 50),
          ),
        ],
        mouseSpeed: SpeedSettings(events: 4, swipeThreshold: 20),
        touchpadSpeed: SpeedSettings(swipeThreshold: 15, rotateThreshold: 5),
        globalSettings: GlobalSettings(
          autoreload: false,
          emergencyCombination: ['backspace', 'enter', 'space'],
          externalVariableAccess: false,
          notificationsConfigError: false,
        ),
      );

      final decoded = decodeConfig(encodeConfig(config, ''));

      expect(decoded.mouseGestures, config.mouseGestures);
      expect(decoded.keyboardGestures, config.keyboardGestures);
      expect(decoded.pointerGestures, config.pointerGestures);
      expect(decoded.touchpadGestures, config.touchpadGestures);
      expect(decoded.touchscreenGestures, config.touchscreenGestures);
      expect(decoded.deviceRules, config.deviceRules);
      expect(decoded.mouseSpeed, config.mouseSpeed);
      expect(decoded.touchpadSpeed, config.touchpadSpeed);
      expect(decoded.globalSettings, config.globalSettings);
    });

    test('empty config encodes and decodes back to empty', () {
      final decoded = decodeConfig(encodeConfig(const Config(), ''));
      expect(decoded.totalGestureCount, 0);
      expect(decoded.deviceRules, isEmpty);
      expect(decoded.globalSettings, const GlobalSettings());
    });

    test('groups round-trip through a device section', () {
      // What round-trips is the structure itself: name, enabled, membership
      // by containment, and (empty) groups.
      const config = Config(
        mouseEntries: [
          GestureEntry.group(
            name: 'Group One',
            children: [
              GestureEntry.single(PressGesture(common: TriggerCommon())),
            ],
          ),
          GestureEntry.group(name: 'Group Two', enabled: false),
        ],
      );

      final decoded = decodeConfig(encodeConfig(config, ''));
      final byName = {
        for (final g in decoded.mouseEntries.whereType<GestureGroup>())
          g.name: g,
      };
      expect(byName.keys, containsAll(['Group One', 'Group Two']));
      expect(byName['Group Two']!.enabled, isFalse);
      expect(byName['Group One']!.children.single, isA<SingleGesture>());
    });

    test('legacy groups:/group: keys migrate to nesting on save', () {
      const original = '''
mouse:
  groups:
    - id: grp_nav
      name: Navigation
  gestures:
    - type: press
      _extra:
        name: A
      group: grp_nav
    - type: wheel
      direction: up
      _extra:
        name: B
''';
      final encoded = encodeConfig(decodeConfig(original), original);
      expect(encoded.contains('groups:'), isFalse);
      expect(encoded.contains('group:'), isFalse);

      final decoded = decodeConfig(encoded);
      final group = decoded.mouseEntries.whereType<GestureGroup>().single;
      expect(group.name, 'Navigation');
      expect(group.gestures.single.common.name, 'A');
      expect(
        decoded.mouseEntries
            .whereType<SingleGesture>()
            .single
            .gesture
            .common
            .name,
        'B',
      );

      // Migrated text is a fixed point from here on.
      expect(encodeConfig(decoded, encoded), encoded);
    });
  });

  group('editor keys', () {
    test('name and enabled are kept under _extra', () {
      const original = '''
mouse:
  gestures: []


touchpad:
  gestures:
    - type: click
      fingers: 2
      _extra:
        name: Click 2
''';
      final decoded = decodeConfig(original);
      expect(decoded.touchpadGestures.single.common.name, 'Click 2');
      expect(encodeConfig(decoded, original), original);
    });

    test('a disabled group comes back disabled from its comment', () {
      const config = Config(
        mouseEntries: [
          GestureEntry.group(
            name: 'Nav',
            enabled: false,
            children: [
              GestureEntry.single(PressGesture(common: TriggerCommon())),
            ],
          ),
        ],
      );
      final encoded = encodeConfig(config, '');
      expect(loadYaml(encoded)['mouse']['gestures'], isNull);

      final group = decodeConfig(encoded).mouseEntries.single as GestureGroup;
      expect(group.name, 'Nav');
      expect(group.enabled, isFalse);
      expect(encodeConfig(decodeConfig(encoded), encoded), encoded);
    });

    test('a group does not hand its _extra down to its gestures', () {
      const original = '''
mouse:
  gestures:
    - _extra:
        name: Nav
      gestures:
        - type: press
''';
      final decoded = decodeConfig(original);
      final group = decoded.mouseEntries.single as GestureGroup;
      expect(group.name, 'Nav');
      expect(group.extra, isEmpty);
      expect(decoded.mouseGestures.single.common.name, isNull);
    });
  });

  group('legacy editor keys', () {
    test('top-level name and enabled are read and moved on save', () {
      const original = '''
mouse:
  gestures:
    - type: press
      name: Old
      actions:
        - enabled: false
          command: echo hi
''';
      final decoded = decodeConfig(original);
      final common = decoded.mouseGestures.single.common;
      expect(common.name, 'Old');
      expect(common.actions.single.enabled, isFalse);

      final encoded = encodeConfig(decoded, original);
      final gesture = (loadYaml(encoded) as YamlMap)['mouse']['gestures'][0];
      expect(gesture.containsKey('name'), isFalse);
      expect(gesture['_extra'], {'name': 'Old'});
      expect(decodeConfig(encoded), decoded);
    });

    test('a top-level group name is read and not handed down', () {
      const original = '''
mouse:
  gestures:
    - name: Nav
      enabled: false
      gestures:
        - type: press
''';
      final group = decodeConfig(original).mouseEntries.single as GestureGroup;
      expect(group.name, 'Nav');
      expect(group.enabled, isFalse);
      expect(group.extra, isEmpty);
      expect(group.gestures.single.common.name, isNull);
    });

    test('a commented-out gesture in the old layout comes back disabled', () {
      const original = '''
mouse:
  gestures:
    # - type: press
    #   name: Old
    #   enabled: false
''';
      final common = decodeConfig(original).mouseGestures.single.common;
      expect(common.name, 'Old');
      expect(common.enabled, isFalse);
    });
  });

  group('encodeConfig merge behavior', () {
    test('removes a device section group block when groups are cleared', () {
      const original = '''
mouse:
  groups:
    - id: g1
      name: Group One
  gestures:
    - type: press
''';
      final decoded = decodeConfig(original);
      // Drop the groups but keep the gesture.
      final cleared = decoded.withEntriesForDevice(
        DeviceType.mouse,
        decoded.mouseEntries.whereType<SingleGesture>().toList(),
      );
      final encoded = encodeConfig(cleared, original);

      expect(encoded.contains('groups'), isFalse);
      expect(decodeConfig(encoded).mouseGestures.length, 1);
    });

    test('removes device_rules block when rules are cleared', () {
      const original = '''
device_rules:
  - ignore: true
''';
      final cleared = decodeConfig(original).copyWith(deviceRules: []);
      final encoded = encodeConfig(cleared, original);
      expect(encoded.contains('device_rules'), isFalse);
    });

    test('deleting every gesture of an optional section saves', () {
      const original = '''
mouse:
  gestures: []
keyboard:
  gestures:
    - type: shortcut
      shortcut: [leftctrl+c]
''';
      final emptied = decodeConfig(
        original,
      ).copyWith(keyboardEntries: const []);
      final encoded = encodeConfig(emptied, original);
      expect(decodeConfig(encoded).keyboardGestures, isEmpty);
    });

    test('omits empty optional device sections', () {
      final encoded = encodeConfig(
        const Config(
          mouseEntries: [
            GestureEntry.single(PressGesture(common: TriggerCommon())),
          ],
        ),
        '',
      );
      // mouse is always written; the other (empty) sections are omitted.
      expect(encoded, contains('mouse'));
      expect(encoded.contains('keyboard'), isFalse);
      expect(encoded.contains('pointer'), isFalse);
      expect(encoded.contains('touchscreen'), isFalse);
    });
  });

  group('native trigger groups', () {
    test('a nested group round-trips without dissolving', () {
      const original = r'''
mouse:
  gestures:
    - conditions:
        - $window_fullscreen == false
      gestures:
        - type: press
          instant: true
          conditions:
            - $cursor_shape == pointer
          actions:
            - on: begin
              command: echo one
        - type: press
          instant: true
          actions:
            - on: begin
              command: echo two
''';
      final config1 = decodeConfig(original);
      final yaml1 = encodeConfig(config1, original);

      // Structure preserved: still one group node wrapping both gestures.
      final config2 = decodeConfig(yaml1);
      // The single-element condition list normalizes to its bare child on the
      // first encode (decode-only sugar); the content is unchanged.
      final groupNode = config2.mouseEntries.single as GestureGroup;
      expect(
        groupNode.conditions,
        const VariableCondition(
          variable: ConditionVariableRef.known('window_fullscreen'),
          operator: ConditionOperator.equals,
          value: ConditionValue.boolean(false),
        ),
      );
      expect(config2.mouseGestures.length, 2);
      expect(groupNode.children, hasLength(2));

      // Textual fixed point.
      final yaml2 = encodeConfig(config2, yaml1);
      expect(yaml2, yaml1);
    });

    test('depth-3 nesting survives decode -> encode -> decode', () {
      const original = r'''
mouse:
  gestures:
    - conditions: $a
      gestures:
        - conditions: $b
          gestures:
            - conditions: $c
              gestures:
                - type: press
                  _extra:
                    name: Deep
                  actions:
                    - command: echo important
''';
      final config1 = decodeConfig(original);
      expect(config1.mouseGestures.single.common.name, 'Deep');

      final yaml1 = encodeConfig(config1, original);
      final config2 = decodeConfig(yaml1);
      expect(config2.mouseGestures.single.common.name, 'Deep');
      final outer = config2.mouseEntries.single as GestureGroup;
      final middle = outer.children.single as GestureGroup;
      final inner = middle.children.single as GestureGroup;
      expect(inner.children.single, isA<SingleGesture>());
      expect(encodeConfig(config2, yaml1), yaml1);
    });

    test('modelled shared trigger properties survive a round-trip', () {
      const original = '''
mouse:
  gestures:
    - id: shared
      resume_timeout: 250
      block_events: false
      mouse_buttons: [ right ]
      speed: fast
      gestures:
        - type: press
''';
      final encoded = encodeConfig(decodeConfig(original), original);
      final group = decodeConfig(
        encoded,
      ).mouseEntries.whereType<GestureGroup>().single;
      expect(group.id, 'shared');
      expect(group.resumeTimeout, 250);
      expect(group.blockEvents, false);
      expect(group.mouseButtons, [MouseButtonValue.right]);
      expect(group.speed, TriggerSpeed.fast);
      expect(group.extra, isEmpty);
      expect(group.gestures.single.common.mouseButtons, isEmpty);
      expect(encodeConfig(decodeConfig(encoded), encoded), encoded);
    });

    test('moving a gesture out of a native group un-nests it', () {
      const original = r'''
mouse:
  gestures:
    - conditions: $a
      gestures:
        - type: press
          _extra:
            name: In
        - type: wheel
          direction: up
          _extra:
            name: AlsoIn
''';
      final config = decodeConfig(original);
      final group = config.mouseEntries.single as GestureGroup;
      final edited = config.withEntriesForDevice(DeviceType.mouse, [
        group.children.first,
        group.copyWith(children: group.children.sublist(1)),
      ]);
      final encoded = encodeConfig(edited, original);

      final reDecoded = decodeConfig(encoded);
      expect(reDecoded.mouseGestures.length, 2);
      expect(
        (reDecoded.mouseEntries.first as SingleGesture).gesture.common.name,
        'In',
      );
      expect(
        (reDecoded.mouseEntries[1] as GestureGroup).gestures.single.common.name,
        'AlsoIn',
      );
    });
  });

  group('typed trigger groups', () {
    const original = r'''
mouse:
  gestures:
    - conditions: $window_class == firefox
      gestures:
        - type: stroke
          mouse_buttons: [ back ]
          gestures:
            - strokes: [ 'MGQA0DMnPMwwAGQA' ]
              actions:
                - input:
                    - keyboard: [ leftctrl+t ]
            - strokes: [ 'MAAAMTNkZAA=' ]
              actions:
                - input:
                    - keyboard: [ leftctrl+n ]
        - type: press
          mouse_buttons: [ forward ]
''';

    GestureGroup strokeGroupOf(Config config) =>
        (config.mouseEntries.single as GestureGroup).children.first
            as GestureGroup;

    test('children take the keys the group hands down', () {
      final config = decodeConfig(original);
      final strokeGroup = strokeGroupOf(config);
      expect(strokeGroup.mouseButtons, [MouseButtonValue.back]);

      final strokes = strokeGroup.gestures.cast<StrokeGesture>().toList();
      expect(strokes.map((g) => g.strokes), const [
        [Stroke('MGQA0DMnPMwwAGQA')],
        [Stroke('MAAAMTNkZAA=')],
      ]);
      expect(strokes.map((g) => g.common.mouseButtons), everyElement(isEmpty));
      expect(
        strokeGroupOf(
          withInheritedValues(config),
        ).gestures.map((g) => g.common.mouseButtons),
        everyElement([MouseButtonValue.back]),
      );
      expect(strokes.map((g) => g.common.actions.length), [1, 1]);
    });

    test('children do not repeat what they inherit', () {
      final encoded = encodeConfig(decodeConfig(original), original);
      expect(
        plainYamlValue(loadYaml(encoded)),
        equals(plainYamlValue(loadYaml(original))),
      );
    });

    test(
      'a child moved out of the group keeps its type, not the group keys',
      () {
        final config = decodeConfig(original);
        final app = config.mouseEntries.single as GestureGroup;
        final strokeGroup = strokeGroupOf(config);
        final edited = config.withEntriesForDevice(DeviceType.mouse, [
          strokeGroup.children.first,
          app.copyWith(
            children: [
              strokeGroup.copyWith(children: strokeGroup.children.sublist(1)),
              ...app.children.skip(1),
            ],
          ),
        ]);

        final encoded = encodeConfig(edited, original);
        final moved = (loadYaml(encoded) as YamlMap)['mouse']['gestures'][0];
        expect(moved['type'], 'stroke');
        expect((moved as YamlMap).containsKey('mouse_buttons'), isFalse);

        final gesture =
            (decodeConfig(encoded).mouseEntries.first as SingleGesture).gesture
                as StrokeGesture;
        expect(gesture.strokes, const [Stroke('MGQA0DMnPMwwAGQA')]);
      },
    );

    YamlMap written(Config config) =>
        (loadYaml(encodeConfig(config, '')) as YamlMap)['mouse']['gestures'][0]
            as YamlMap;

    test('a group whose gestures share a type writes it once', () {
      final group = written(
        decodeConfig('''
mouse:
  gestures:
    - _extra:
        name: Buttons
      gestures:
        - type: press
          _extra:
            name: A
        - type: press
          _extra:
            name: B
'''),
      );
      expect(group['type'], 'press');
      expect(
        (group['gestures'] as YamlList).map((g) => (g as YamlMap)['type']),
        everyElement(isNull),
      );
    });

    test('nested groups sharing a type write it on the outermost', () {
      final outer = written(
        decodeConfig('''
mouse:
  gestures:
    - _extra:
        name: Outer
      gestures:
        - _extra:
            name: Inner
          gestures:
            - type: press
              _extra:
                name: A
        - type: press
          _extra:
            name: B
'''),
      );
      expect(outer['type'], 'press');
      expect((outer['gestures'][0] as YamlMap).containsKey('type'), isFalse);
    });

    test('another type joining a group puts the type back on each', () {
      final config = decodeConfig(original);
      final strokeGroup = strokeGroupOf(config);
      final app = config.mouseEntries.single as GestureGroup;
      final edited = config.withEntriesForDevice(DeviceType.mouse, [
        app.copyWith(
          children: [
            strokeGroup.copyWith(
              children: [
                ...strokeGroup.children,
                const GestureEntry.single(
                  PressGesture(common: TriggerCommon()),
                ),
              ],
            ),
            ...app.children.skip(1),
          ],
        ),
      ]);

      final group = written(edited)['gestures'][0] as YamlMap;
      expect(group.containsKey('type'), isFalse);
      expect(
        (group['gestures'] as YamlList).map((g) => (g as YamlMap)['type']),
        ['stroke', 'stroke', 'press'],
      );
    });
  });

  group('action groups', () {
    test('nested actions survive a round-trip at every depth', () {
      const original = r'''
mouse:
  gestures:
    - type: press
      actions:
        - on: begin
          one:
            - conditions: $window_class == konsole
              command: echo konsole
            - one:
                - sleep: 5
            - command: echo fallback
''';
      final decoded = decodeConfig(original);
      final encoded = encodeConfig(decoded, original);

      expect(decodeConfig(encoded), decoded);
      expect(encoded, contains('one:'));
    });

    test('a disabled nested action is commented out and recovered', () {
      const original = '''
mouse:
  gestures:
    - type: press
      actions:
        - one:
            - sleep: 5
            - sleep: 10
''';
      final decoded = decodeConfig(original);
      final group = decoded.mouseGestures.single.common.actions.single.action;
      final disabled = (group as ActionGroup).actions.first.copyWith(
        enabled: false,
      );
      final edited = decoded.copyWith(
        mouseEntries: [
          GestureEntry.single(
            decoded.mouseGestures.single.withCommon(
              decoded.mouseGestures.single.common.copyWith(
                actions: [
                  TriggerAction(
                    action: ActionGroup(
                      actions: [disabled, group.actions.last],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );

      final encoded = encodeConfig(edited, original);
      expect(encoded, contains('# - sleep: 5'));
      expect(encoded, contains('- sleep: 10'));

      final reDecoded = decodeConfig(encoded);
      final reGroup =
          reDecoded.mouseGestures.single.common.actions.single.action
              as ActionGroup;
      expect(reGroup.actions.first.enabled, false);
      expect(reGroup.actions.last.enabled, isNull);
    });

    test('a note inside an action commented at key indent survives', () {
      const original = '''
mouse:
  gestures:
    - type: press
      actions:
      # - sleep: 5
      #   # keep me
        - sleep: 10
''';
      final decoded = decodeConfig(original);
      final gesture = decoded.mouseGestures.single;
      final edited = decoded.copyWith(
        mouseEntries: [
          GestureEntry.single(
            gesture.withCommon(gesture.common.copyWith(threshold: '7')),
          ),
        ],
      );

      final encoded = encodeConfig(edited, original);
      expect(encoded, contains('threshold:'));
      expect(encoded, contains('# keep me'));
    });

    test('a note inside a disabled nested action survives an edit', () {
      const original = '''
mouse:
  gestures:
    - type: press
      actions:
        - one:
            # - sleep: 5
              # # keep me
              # _extra:
                # enabled: false
            - sleep: 10
''';
      final decoded = decodeConfig(original);
      final gesture = decoded.mouseGestures.single;
      final edited = decoded.copyWith(
        mouseEntries: [
          GestureEntry.single(
            gesture.withCommon(gesture.common.copyWith(threshold: '7')),
          ),
        ],
      );

      final encoded = encodeConfig(edited, original);
      expect(encoded, contains('threshold:'));
      expect(encoded, contains('# # keep me'));
    });
  });

  group('indentless lists', () {
    const original = '''
mouse:
  gestures:
    - type: press
      actions:
      # - sleep: 5
      - sleep: 10
      # - sleep: 6
''';

    List<(int, bool?)> actionsOf(Config config) => [
      for (final action in config.mouseGestures.single.common.actions)
        ((action.action as SleepAction).milliseconds, action.enabled),
    ];

    const expected = [(5, false), (10, null), (6, false)];

    test('commented items at the list indent load as disabled', () {
      expect(actionsOf(decodeConfig(original)), expected);
    });

    test('an unchanged list saves with its disabled items still commented', () {
      final encoded = encodeConfig(decodeConfig(original), original);
      final live = (loadYaml(encoded) as YamlMap)['mouse']['gestures'][0];
      expect(live['actions'], hasLength(1));
      expect(actionsOf(decodeConfig(encoded)), expected);
    });

    test('an edited gesture saves and reloads its disabled items', () {
      final decoded = decodeConfig(original);
      final gesture = decoded.mouseGestures.single;
      final edited = decoded.copyWith(
        mouseEntries: [
          GestureEntry.single(
            gesture.withCommon(gesture.common.copyWith(threshold: '7')),
          ),
        ],
      );
      expect(actionsOf(decodeConfig(encodeConfig(edited, original))), expected);
    });
  });

  group('single-child none group', () {
    test('survives a round-trip instead of collapsing to its child', () {
      const original = r'''
mouse:
  gestures:
    - type: press
      conditions:
        none:
          - $window_class == FreeCAD
''';
      final encoded = encodeConfig(decodeConfig(original), original);
      expect(encoded, contains('none:'));

      final reDecoded = decodeConfig(encoded);
      expect(
        reDecoded.mouseGestures.single.common.conditions,
        decodeConfig(original).mouseGestures.single.common.conditions,
      );
    });
  });

  group('blank line preservation', () {
    test('unchanged sections keep their blank lines', () {
      const original = '''
autoreload: true


mouse:

  gestures:

    - type: press
      _extra:
        name: A

    - type: wheel
      direction: up

device_rules:

  - grab: true
''';
      final encoded = encodeConfig(decodeConfig(original), original);
      expect(encoded, original);
    });

    test('a finger range survives an edit to its section', () {
      const original = '''
touchpad:
  gestures:
    - type: swipe
      fingers: 3-4
      direction: left
      actions:
        - command: konsole
    - type: tap
      fingers: 2
''';
      final decoded = decodeConfig(original);
      expect(
        decoded.touchpadGestures.map((g) => g.fingers),
        const [FingerRange(min: 3, max: 4), FingerRange(min: 2, max: 2)],
      );

      final tap = decoded.touchpadGestures.last as TouchpadTapGesture;
      final edited = decoded.withEntriesForDevice(DeviceType.touchpad, [
        GestureEntry.single(decoded.touchpadGestures.first),
        GestureEntry.single(tap.copyWith(fingers: null)),
      ]);
      final encoded = encodeConfig(edited, original);

      expect(encoded, contains('fingers: 3-4\n'));
      expect(decodeConfig(encoded).touchpadGestures.map((g) => g.fingers), [
        const FingerRange(min: 3, max: 4),
        null,
      ]);
    });

    test('editing one section leaves blank lines in the others', () {
      const original = '''
mouse:
  gestures:

    - type: press
      _extra:
        name: A

    - type: wheel
      direction: up

touchpad:
  gestures:

    - type: tap
      fingers: 3
''';
      final decoded = decodeConfig(original);
      final edited = decoded.withEntriesForDevice(DeviceType.touchpad, [
        GestureEntry.single(
          (decoded.touchpadGestures.first as TouchpadTapGesture).copyWith(
            fingers: const FingerRange(min: 4, max: 4),
          ),
        ),
      ]);
      final encoded = encodeConfig(edited, original);

      // The untouched mouse section keeps its internal blank lines...
      expect(encoded, contains('        name: A\n\n    - type: wheel'));
      // ...while the edited touchpad section is rewritten with the new value.
      expect(encoded, contains('fingers: 4'));
    });

    test('a rewritten section is spaced out again', () {
      const original = '''
mouse:
  gestures:
    - type: press
      _extra:
        name: A
    - type: wheel
      direction: up
touchpad:
  gestures:
    - type: tap
      fingers: 3
''';
      final decoded = decodeConfig(original);
      final edited = decoded.withEntriesForDevice(DeviceType.mouse, [
        ...decoded.mouseEntries,
        const GestureEntry.single(
          PressGesture(common: TriggerCommon(name: 'C')),
        ),
      ]);
      final encoded = encodeConfig(edited, original);

      expect(encoded, contains('        name: A\n\n    - type: wheel'));
      expect(encoded, contains('      direction: up\n\n    - type: press'));
      expect(encoded, contains('\n\n\ntouchpad:'));
    });

    test('a group nests its gestures with the same spacing', () {
      const config = Config(
        mouseEntries: [
          GestureEntry.group(
            name: 'Nav',
            children: [
              GestureEntry.single(
                PressGesture(common: TriggerCommon(name: 'A')),
              ),
              GestureEntry.single(
                PressGesture(common: TriggerCommon(name: 'B')),
              ),
            ],
          ),
        ],
      );

      expect(
        encodeConfig(config, ''),
        contains(
          '        - _extra:\n'
          '            name: A\n'
          '\n'
          '        - _extra:\n'
          '            name: B',
        ),
      );
    });
  });

  group('multi-line function bodies', () {
    const original = '''
mouse:
  gestures:
    - type: press
      actions:
        - on: tick
          function: |
            () => {
                const p = pointerPositionVariable.value;
                input.virtualMouse.mouseWheel(new Point(p.x, p.y));
            }
''';

    test('an action body stays a literal block instead of an escaped line', () {
      final encoded = encodeConfig(decodeConfig(original), original);

      expect(encoded, contains('function: |-'));
      expect(encoded, isNot(contains(r'\n')));
      expect(
        decodeConfig(encoded).mouseGestures.first.common.actions.first.action,
        const FunctionAction(
          expression:
              '() => {\n'
              '    const p = pointerPositionVariable.value;\n'
              '    input.virtualMouse.mouseWheel(new Point(p.x, p.y));\n'
              '}',
        ),
      );
    });

    test('a disabled body with a blank line comes back whole', () {
      const config = Config(
        mouseEntries: [
          GestureEntry.single(
            PressGesture(
              common: TriggerCommon(
                actions: [
                  TriggerAction(
                    enabled: false,
                    action: FunctionAction(expression: 'a()\n\nb()'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );

      final action = decodeConfig(
        encodeConfig(config, ''),
      ).mouseGestures.single.common.actions.single;
      expect(action.enabled, isFalse);
      expect(action.action, const FunctionAction(expression: 'a()\n\nb()'));
    });

    test('re-encoding a written body changes nothing', () {
      final encoded = encodeConfig(decodeConfig(original), original);
      expect(encodeConfig(decodeConfig(encoded), encoded), encoded);
    });

    test('a condition body stays a literal block too', () {
      const withCondition = '''
mouse:
  gestures:
    - type: press
      conditions:
        function: |
          () => {
              return true;
          }
      actions:
        - command: ls
''';
      final encoded = encodeConfig(
        decodeConfig(withCondition),
        withCondition,
      );

      expect(encoded, contains('function: |-'));
      expect(
        decodeConfig(encoded).mouseGestures.first.common.conditions,
        const FunctionCondition(
          expression: '() => {\n    return true;\n}',
        ),
      );
    });

    test('a single-line body stays on its line, unquoted', () {
      const oneLiner = '''
mouse:
  gestures:
    - type: press
      actions:
        - function: () => initialDirection = "l"
''';
      final encoded = encodeConfig(decodeConfig(oneLiner), oneLiner);

      expect(encoded, contains('- function: () => initialDirection = "l"'));
      expect(encoded, isNot(contains('|-')));
    });
  });

  group('mouse button names', () {
    List<MouseButtonValue> buttonsOf(String yaml) =>
        decodeConfig(yaml).mouseGestures.single.common.mouseButtons;

    test('legacy extra1..extra5 names map to their modern equivalents', () {
      expect(
        buttonsOf('''
mouse:
  gestures:
    - type: press
      mouse_buttons: [ extra1, extra2, extra3, extra4, extra5 ]
'''),
        [
          MouseButtonValue.back,
          MouseButtonValue.forward,
          MouseButtonValue.task,
          MouseButtonValue.side,
          MouseButtonValue.extra,
        ],
      );
    });

    test('names are matched case-insensitively, as the daemon does', () {
      expect(
        buttonsOf('''
mouse:
  gestures:
    - type: press
      mouse_buttons: [ SIDE, Extra1 ]
'''),
        [MouseButtonValue.side, MouseButtonValue.back],
      );
    });

    test('a legacy name is not dropped when the config is saved', () {
      const source = '''
mouse:
  gestures:
    - type: press
      mouse_buttons: [ extra1 ]
      actions:
        - command: echo hi
''';
      final encoded = encodeConfig(decodeConfig(source), source);
      expect(encoded, contains('mouse_buttons'));
      expect(decodeConfig(encoded).mouseGestures.single.common.mouseButtons, [
        MouseButtonValue.back,
      ]);
    });

    test("other enums accept the daemon's casing too", () {
      final config = decodeConfig('''
mouse:
  gestures:
    - type: press
      actions:
        - on: END_CANCEL
          command: echo hi
''');
      expect(
        config.mouseGestures.single.common.actions.single.on,
        TriggerOn.endCancel,
      );
    });
  });
}
