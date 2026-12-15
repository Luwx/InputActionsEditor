import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/model/action.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/model/enums.dart';
import 'package:input_actions_editor/model/gesture_entry.dart';
import 'package:input_actions_editor/store/config_controller.dart';

/// [config] with an editId on every gesture, group and action.
Config assignEditIds(Config config) => ConfigTree(config).root.draft;

/// [to] with [from]'s editIds, matched by tree position.
Config preserveNodeIds({required Config from, required Config to}) {
  List<TriggerAction> actions(
    List<TriggerAction> from,
    List<TriggerAction> to,
  ) => [
    for (final (i, action) in to.indexed)
      if (i >= from.length)
        action
      else
        action.copyWith(
          editId: from[i].editId,
          action: switch ((from[i].action, action.action)) {
            (ActionGroup(actions: final a), ActionGroup(actions: final b)) =>
              ActionGroup(actions: actions(a, b)),
            (_, final other) => other,
          },
        ),
  ];

  List<GestureEntry> nodes(List<GestureEntry> from, List<GestureEntry> to) => [
    for (final (i, node) in to.indexed)
      switch ((i < from.length ? from[i] : null, node)) {
        (SingleGesture(gesture: final a), SingleGesture(gesture: final b)) =>
          GestureEntry.single(
            b.withCommon(
              b.common.copyWith(
                editId: a.common.editId,
                actions: actions(a.common.actions, b.common.actions),
              ),
            ),
          ),
        (final GestureGroup a, final GestureGroup b) => b.copyWith(
          editId: a.editId,
          children: nodes(a.children, b.children),
        ),
        _ => node,
      },
  ];

  var result = to;
  for (final device in DeviceType.values) {
    result = result.withEntriesForDevice(
      device,
      nodes(from.entriesForDevice(device), to.entriesForDevice(device)),
    );
  }
  return result;
}

/// Seeds a session whose draft and saved baseline are the same config.
///
// The future resolves synchronously so the first build already sees AsyncData:
// widgets that read `requireValue` are pumped without the root load gate.
class SeededController extends ConfigController {
  SeededController(this.seed);

  final Config seed;

  @override
  Future<EditSession> build() =>
      SynchronousFuture(startSession(draft: seed, saved: seed));
}

/// Seeds a session whose saved baseline differs from the draft. The two share
/// edit ids by position, so an identity location addresses the same gesture in
/// both snapshots, as it does after a load followed by edits.
class DivergingController extends ConfigController {
  DivergingController({required this.current, this.saved});

  final Config current;
  final Config? saved;

  @override
  Future<EditSession> build() {
    final draft = assignEditIds(current);
    return SynchronousFuture(
      startSession(
        draft: draft,
        saved: saved == null ? null : preserveNodeIds(from: draft, to: saved!),
      ),
    );
  }
}

ProviderContainer seededContainer(Config seed) {
  final container = ProviderContainer(
    overrides: [
      configControllerProvider.overrideWith(() => SeededController(seed)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

ConfigController notifierOf(ProviderContainer c) =>
    c.read(configControllerProvider.notifier);

EditSession sessionOf(ProviderContainer c) =>
    c.read(configControllerProvider).value!;

Config configOf(ProviderContainer c) => sessionOf(c).draft;
