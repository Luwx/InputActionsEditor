import 'package:flutter/material.dart' hide Action;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:input_actions_editor/domain/edit/config_queries.dart';
import 'package:input_actions_editor/domain/edit/locations.dart';
import 'package:input_actions_editor/l10n/app_localizations.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';
import 'package:input_actions_editor/model/mouse_gesture.dart';
import 'package:input_actions_editor/model/trigger_common.dart';
import 'package:input_actions_editor/store/config_controller.dart';
import 'package:input_actions_editor/ui/common/sliver_smart_anchor.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/actions/widgets/action_list/action_list_editor.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/group/group_settings_view.dart';
import 'package:input_actions_editor/ui/features/gestures/editor/state/edit_location_scope.dart';

import '../../../../helpers/load_fonts.dart';
import '../../../../helpers/seeded_config_controller.dart';
import '../../../../helpers/themed_app.dart';

const _groupEditId = 901;
const _gestureEditId = 9001;

const _groupConfig = Config(
  mouseEntries: [
    GestureEntry.group(
      name: 'G1',
      editId: _groupEditId,
      threshold: '10',
      children: [GestureEntry.single(PressGesture(common: TriggerCommon()))],
    ),
  ],
);

const _actionConfig = Config(
  mouseEntries: [
    GestureEntry.single(
      WheelGesture(
        direction: WheelDirection.down,
        common: TriggerCommon(
          editId: _gestureEditId,
          actions: [
            TriggerAction(
              action: CommandAction(command: 'first'),
              on: TriggerOn.update,
              interval: '4',
            ),
          ],
        ),
      ),
    ),
  ],
);

Future<ProviderContainer> _pump(
  WidgetTester tester,
  ConfigController Function() controller,
  Widget child,
) async {
  tester.view
    ..physicalSize = const Size(1000, 1600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(
    overrides: [configControllerProvider.overrideWith(controller)],
  );
  addTearDown(container.dispose);
  await container.read(configControllerProvider.future);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: themedApp(FScaffold(child: child)),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Finder _fieldWithHint(String hint) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is FTextField && widget.hint == hint,
  ),
  matching: find.byType(EditableText),
);

String _textOf(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).controller.text;

Future<void> _type(WidgetTester tester, Finder field, String text) async {
  await tester.enterText(field, text);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadAppFonts);

  group('threshold', () {
    const location = GestureGroupLocation(
      device: DeviceType.mouse,
      editId: _groupEditId,
    );

    Future<ProviderContainer> pumpGroup(WidgetTester tester) => _pump(
      tester,
      () => SeededController(_groupConfig),
      const GroupSettingsView(location: location),
    );

    Finder field(WidgetTester tester) => _fieldWithHint(
      AppLocalizations.of(
        tester.element(find.byType(GroupSettingsView)),
      ).triggerFieldThresholdHint,
    );

    String? stored(ProviderContainer container) => gestureGroupAt(
      container.read(draftConfigProvider),
      location,
    )?.threshold;

    testWidgets('text that is not a number is rejected', (tester) async {
      final container = await pumpGroup(tester);

      await _type(tester, field(tester), 'abc');

      expect(_textOf(tester, field(tester)), '10');
      expect(stored(container), '10');
    });

    testWidgets('a number and a range are taken', (tester) async {
      final container = await pumpGroup(tester);

      await _type(tester, field(tester), '0.5');
      expect(stored(container), '0.5');

      await _type(tester, field(tester), '50-200');
      expect(stored(container), '50-200');
    });
  });

  group('interval', () {
    const gesture = GestureLocation(
      device: DeviceType.mouse,
      editId: _gestureEditId,
    );

    Future<ProviderContainer> pumpActions(WidgetTester tester) async {
      final anchorController = ScrollAnchorController();
      final scrollController = ScrollController();
      final container = await _pump(
        tester,
        () => SeededController(_actionConfig),
        CustomScrollView(
          controller: scrollController,
          slivers: [
            SliverSmartAnchor(
              controller: anchorController,
              scrollPosition: () => scrollController.hasClients
                  ? scrollController.position
                  : null,
              child: ScrollAnchorScope(
                controller: anchorController,
                child: EditLocationScope(
                  gesture: gesture,
                  child: ActionListEditor(
                    source: ActionSource.gesture(gesture.editId),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      await tester.tap(find.byIcon(FLucideIcons.chevronDown));
      await tester.pumpAndSettle();
      return container;
    }

    Finder field(WidgetTester tester) => _fieldWithHint(
      AppLocalizations.of(
        tester.element(find.byType(ActionListEditor)),
      ).actionIntervalHint,
    );

    String? stored(ProviderContainer container) {
      final config = container.read(draftConfigProvider);
      return allActions(
        gestureAt(config, gesture)!.common.actions,
      ).single.interval;
    }

    testWidgets('text that is not a number is rejected', (tester) async {
      final container = await pumpActions(tester);

      await _type(tester, field(tester), 'abc');

      expect(_textOf(tester, field(tester)), '4');
      expect(stored(container), '4');
    });

    testWidgets('a signed number and a bare sign are taken', (tester) async {
      final container = await pumpActions(tester);

      await _type(tester, field(tester), '-10');
      expect(stored(container), '-10');

      await _type(tester, field(tester), '+');
      expect(stored(container), '+');
    });
  });
}
