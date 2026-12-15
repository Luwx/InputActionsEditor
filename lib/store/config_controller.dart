import 'package:edit_tree/edit_tree.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:input_actions_editor/app_state/app/local_settings_provider.dart';
import 'package:input_actions_editor/data/config_repository.dart';
import 'package:input_actions_editor/domain/config_issues.dart';
import 'package:input_actions_editor/domain/diff/config_slices.dart';
import 'package:input_actions_editor/domain/edit/config_tree.dart';
import 'package:input_actions_editor/domain/edit/edit_reveal.dart';
import 'package:input_actions_editor/domain/edit/edit_scope.dart';
import 'package:input_actions_editor/domain/edit/edit_session.dart';
import 'package:input_actions_editor/model/config.dart';
import 'package:input_actions_editor/store/edit_reveal_provider.dart';

export 'package:input_actions_editor/domain/edit/edit_session.dart';

/// Handle edits + save/load.
/// Keep undo/redo per [EditScope], so Ctrl+Z stay local to an editor.
/// A scopeless undo takes the newest step of any scope.
class ConfigController extends AsyncNotifier<EditSession> {
  String _originalText = '';

  /// Time window to merge steps sharing a coalesce key into one undo step.
  @visibleForTesting
  Duration get coalesceWindow => _coalesceWindow;

  @visibleForTesting
  set coalesceWindow(Duration window) {
    _coalesceWindow = window;
    _tree?.history.coalesceWindow = window;
  }

  Duration _coalesceWindow = const Duration(milliseconds: 500);

  /// Turn off merge if test need one-by-one undo.
  @visibleForTesting
  bool coalesceEnabled = true;

  @visibleForTesting
  DateTime Function() get clock => _clock;

  @visibleForTesting
  set clock(DateTime Function() clock) {
    _clock = clock;
    _tree?.history.clock = clock;
  }

  DateTime Function() _clock = DateTime.now;

  ConfigRepository get _repository => ref.read(configRepositoryProvider);

  @override
  Future<EditSession> build() async {
    try {
      final (config, text) = await _repository.load();
      return _opened(config, text);
    } on Object catch (error) {
      // A corrupt/unreadable config must not brick the app: start empty so the
      // user can still create or open another config. The original file is left
      // untouched; the failure is surfaced as a toast (see MainShell).
      _originalText = '';
      ref.read(configLoadErrorProvider.notifier).report(error);
      ref.read(configIssuesProvider.notifier).clear();
      return startSession(draft: const Config(), saved: const Config());
    }
  }

  ConfigTree? _tree;

  @protected
  EditSession startSession({
    required Config draft,
    Config? saved,
    bool normalize = false,
  }) {
    final tree = ConfigTree(draft, saved: saved);
    if (normalize) tree.silently(tree.normalize);
    _tree?.onChange = null;
    _tree = tree;
    tree
      ..history.coalesceWindow = _coalesceWindow
      ..history.clock = _clock
      ..onChange = () => state = AsyncData(EditSession(tree.root));
    return EditSession(tree.root);
  }

  Object? _editSource;

  /// Tags edits made inside [run] as coming from the editor [source], so only
  /// that editor's own burst folds into one undo step. Innermost tag wins.
  void tagEdits(Object source, VoidCallback run) {
    if (_editSource != null) {
      run();
      return;
    }
    _editSource = source;
    try {
      run();
    } finally {
      _editSource = null;
    }
  }

  /// Runs [body] against the document as one undo step. Steps of the same
  /// [slot] from the same tagged source fold together within
  /// [coalesceWindow].
  void edit(void Function(ConfigTree tree) body, {Object? slot}) {
    final tree = _tree;
    if (tree == null) return;
    final source = _editSource;
    final key = !coalesceEnabled
        ? null
        : source == null
        ? slot
        : (slot, source);
    tree.edit(() => body(tree), coalesce: key);
  }

  void setField<V, T>(
    TrackedValue<V>? Function(ConfigTree tree) target,
    Field<V, T> field,
    T value,
  ) => edit((tree) {
    final cell = target(tree);
    if (cell == null || !field.canRead(cell.value)) return;
    cell.value = field.write(cell.value, value);
  });

  void setSetting<T>(Field<Config, T> field, T value) =>
      setField((tree) => tree.root.settings, field, value);

  /// Put [field]'s saved value back, as an undoable edit.
  void revertField<V, T>(
    TrackedValue<V>? Function(ConfigTree tree) target,
    Field<V, T> field,
  ) => edit((tree) {
    final cell = target(tree);
    if (cell == null ||
        !cell.hasSaved ||
        !field.canRead(cell.saved) ||
        !field.canRead(cell.value)) {
      return;
    }
    cell.value = field.restore(cell.value, cell.saved);
  });

  void undo({EditScope? scope}) => _step(undo: true, scope: scope);

  void redo({EditScope? scope}) => _step(undo: false, scope: scope);

  void _step({required bool undo, EditScope? scope}) {
    final tree = _tree;
    if (tree == null) return;
    final entry = undo ? tree.undo(scope: scope) : tree.redo(scope: scope);
    if (entry == null) return;
    ref.read(editRevealProvider.notifier).show(revealOf(entry, undone: undo));
  }

  bool canUndo({EditScope? scope}) =>
      _tree?.history.canUndo(scope: scope) ?? false;

  bool canRedo({EditScope? scope}) =>
      _tree?.history.canRedo(scope: scope) ?? false;

  void discardChanges() {
    final tree = _tree;
    if (tree == null || !tree.root.hasSaved || !tree.root.dirty.isDirty) return;
    tree
      ..history.clear()
      ..silently(tree.root.discard);
  }

  /// Reset only settings slice to saved baseline.
  /// Keep gesture edits. Not undoable, same as [discardChanges].
  void discardSettings() {
    final tree = _tree;
    if (tree == null || !tree.root.settings.dirty.canRevert) return;
    tree
      ..history.forget(const SettingsScope())
      ..silently(tree.root.settings.discard);
  }

  /// Reset only gesture slice to saved baseline.
  /// Keep settings edits. Not undoable, same as [discardChanges].
  void discardGestures() {
    final tree = _tree;
    if (tree == null || !tree.root.gesturesDirty.canRevert) return;
    tree
      ..history.forget(const GesturesScope())
      ..silently(() {
        for (final list in tree.root.trees) {
          list.discard();
        }
      });
  }

  /// Whether the document now on disk matches the draft. False means the write
  /// failed and the error is on [configSaveErrorProvider].
  Future<bool> save() async {
    final session = state.value;
    if (session == null || !session.isDirty) return true;
    return _saveSlice(session.draft);
  }

  Future<void> openInTextEditor() async {
    final session = state.value ?? await future;
    if (!await _repository.exists()) {
      final draft = session.draft;
      await _write(draft);
      final tree = _tree;
      tree?.silently(() => tree.root.takeBaseline(draft));
    }
    await _repository.openInTextEditor();
  }

  /// Save only settings slice.
  /// Gesture data from disk stay as-is, draft gesture edits stay unsaved.
  /// Mirror of [saveGestures].
  Future<bool> saveSettings() async {
    final session = state.value;
    if (session == null || !session.settingsDirty.isDirty) return true;
    final saved = session.saved;
    // No saved baseline yet (ex: just picked file), so do full save.
    if (saved == null) return save();
    return _saveSlice(
      withGestureSliceFrom(session.draft, saved),
      gestures: false,
    );
  }

  /// Save only gesture slice.
  /// Settings on disk stay same, unsaved settings edits stay in memory.
  /// Mirror of [saveSettings].
  Future<bool> saveGestures() async {
    final session = state.value;
    if (session == null || !session.gesturesDirty.isDirty) return true;
    final saved = session.saved;
    if (saved == null) return save();
    return _saveSlice(
      withGestureSliceFrom(saved, session.draft),
      settings: false,
    );
  }

  /// Writes [toWrite] and takes it as the baseline of the slices it carries.
  Future<bool> _saveSlice(
    Config toWrite, {
    bool settings = true,
    bool gestures = true,
  }) async {
    final tree = _tree;
    if (tree == null) return false;
    try {
      await _write(toWrite);
      tree.silently(
        () => tree.root.takeBaseline(
          toWrite,
          own: settings,
          children: gestures,
        ),
      );
      ref.read(configSaveErrorProvider.notifier).clear();
      return true;
    } on Object catch (error) {
      // Keep the draft as-is; nothing was persisted.
      ref.read(configSaveErrorProvider.notifier).report(error);
      return false;
    }
  }

  /// Writes [toWrite], keeping the produced text as the base for later merges.
  Future<void> _write(Config toWrite) async {
    _originalText = await _repository.save(
      toWrite,
      _originalText,
      backups: ref.read(backupPolicyProvider),
    );
  }

  Future<void> reload() => _reopen(_repository.load);

  /// [config], read from [text], as both the draft and the baseline.
  EditSession _opened(Config config, String text) {
    _originalText = text;
    ref.read(configLoadErrorProvider.notifier).clear();
    ref.read(configIssuesProvider.notifier).report(config, text);
    return startSession(draft: config, saved: config);
  }

  Future<void> _reopen(Future<(Config, String)> Function() load) async {
    try {
      final (config, text) = await load();
      state = AsyncData(_opened(config, text));
    } on Object catch (error) {
      // Keep the current config; surface the failure.
      ref.read(configLoadErrorProvider.notifier).report(error);
    }
  }

  /// Replace current config with an empty one.
  void newConfig() {
    const empty = Config();
    _originalText = '';
    ref.read(configIssuesProvider.notifier).clear();
    state = AsyncData(startSession(draft: empty, saved: empty));
  }

  /// Replace current config with one parsed from [text].
  void loadFromText(String text) {
    final config = _repository.decodeFromText(text);
    _originalText = text;
    ref.read(configIssuesProvider.notifier).report(config, text);
    state = AsyncData(startSession(draft: config, saved: config));
  }

  /// Merge a config parsed from [text] into the current draft (non-undoable).
  void mergeFromText(String text) {
    final session = state.value;
    if (session == null) return;
    final current = session.draft;
    final incoming = _repository.decodeFromText(text);
    final merged = current.copyWith(
      mouseEntries: [...current.mouseEntries, ...incoming.mouseEntries],
      keyboardEntries: [
        ...current.keyboardEntries,
        ...incoming.keyboardEntries,
      ],
      pointerEntries: [...current.pointerEntries, ...incoming.pointerEntries],
      touchpadEntries: [
        ...current.touchpadEntries,
        ...incoming.touchpadEntries,
      ],
      touchscreenEntries: [
        ...current.touchscreenEntries,
        ...incoming.touchscreenEntries,
      ],
      deviceRules: [...current.deviceRules, ...incoming.deviceRules],
      mouseSpeed: current.mouseSpeed ?? incoming.mouseSpeed,
      touchpadSpeed: current.touchpadSpeed ?? incoming.touchpadSpeed,
      touchscreenSpeed: current.touchscreenSpeed ?? incoming.touchscreenSpeed,
    );
    ref.read(configIssuesProvider.notifier).report(merged, text);
    state = AsyncData(
      startSession(draft: merged, saved: session.saved, normalize: true),
    );
  }

  /// Serialize the current draft to YAML text.
  String configToYamlText() {
    final config = state.value?.draft ?? const Config();
    return _repository.encodeToText(config, _originalText);
  }

  /// Returns null if [text] is valid, or an error message if parsing fails.
  String? validateConfigText(String text) {
    try {
      _repository.decodeFromText(text);
      return null;
    } on Object catch (e) {
      return e.toString();
    }
  }

  Future<bool> saveAs() async {
    final config = state.value?.draft;
    if (config == null) return false;
    final path = await _repository.pickSavePath();
    if (path == null || path.isEmpty) return false;
    await _repository.saveToPath(config, _originalText, path);
    return true;
  }

  Future<bool> loadFromPicker({void Function()? onBeforeLoad}) async {
    final path = await _repository.pickPath();
    if (path != null && path.isNotEmpty) {
      onBeforeLoad?.call();
      await loadFromFile(path);
      return true;
    }
    return false;
  }

  Future<void> loadFromFile(String path) =>
      _reopen(() => _repository.loadFromPath(path));
}

final configControllerProvider =
    AsyncNotifierProvider<ConfigController, EditSession>(ConfigController.new);

/// The most recent config load failure (corrupt/unreadable file), or null.
///
/// [ConfigController] never enters an error state — on a failed load it falls
/// back to an empty config and records the error here, so the app stays usable.
/// The shell watches this and surfaces it as a toast with a retry action.
class ConfigLoadErrorController extends Notifier<Object?> {
  @override
  Object? build() => null;

  void report(Object? error) {
    if (error == state) return;
    state = error;
  }

  void clear() => state = null;
}

final configLoadErrorProvider =
    NotifierProvider<ConfigLoadErrorController, Object?>(
      ConfigLoadErrorController.new,
    );

/// Why the last write failed, or null. Mirror of [configLoadErrorProvider]:
/// a failed save leaves the draft untouched, so the only sign of it is here.
final configSaveErrorProvider =
    NotifierProvider<ConfigLoadErrorController, Object?>(
      ConfigLoadErrorController.new,
    );

/// Conditions in the loaded config the decoder could not model, or empty.
///
/// Unlike [configLoadErrorProvider] the file parsed fine and the app is fully
/// usable; the risk is that saving overwrites those conditions with our
/// misreading of them, so the shell surfaces them once per load.
class ConfigIssuesController extends Notifier<List<ConfigIssue>> {
  @override
  List<ConfigIssue> build() => const [];

  void report(Config config, String sourceText) =>
      state = findConfigIssues(config, sourceText);

  void clear() => state = const [];
}

final configIssuesProvider =
    NotifierProvider<ConfigIssuesController, List<ConfigIssue>>(
      ConfigIssuesController.new,
    );

/// The current editing session, unwrapped. Safe to read only below the root
/// load gate (see `App`), which guarantees the config has resolved; calling
/// `requireValue` before then throws by design (fail-fast on a real bug).
final configSessionProvider = Provider<EditSession>(
  (ref) => ref.watch(configControllerProvider.select((s) => s.requireValue)),
);

/// The live editable draft. A convenience selector over [configSessionProvider]
/// for consumers that only render the document, not the saved baseline.
final draftConfigProvider = Provider<Config>(
  (ref) =>
      ref.watch(configControllerProvider.select((s) => s.requireValue.draft)),
);

/// Watches a pure projection of the live [EditSession].
///
/// Every projection provider must depend on [configControllerProvider] in a
/// single hop, which this helper enforces by construction. Chains of derived
/// providers are not safe to watch from widgets: an intermediate element whose
/// listeners are all gone gets paused, misses controller updates, and is
/// flushed lazily the next time something watches through it. When that
/// something is a tile mounting during sliver layout, the flush invalidates
/// the other paused providers downstream mid-build and riverpod calls
/// `setState` on the root `UncontrolledProviderScope`, "setState() or
/// markNeedsBuild() called during build". The controller itself is never
/// stale, so a single-hop select has nothing to flush at mount time.
T selectSession<T>(Ref ref, T Function(EditSession session) project) =>
    ref.watch(configControllerProvider.select((s) => project(s.requireValue)));

/// [selectSession] for widgets.
extension SessionWatch on WidgetRef {
  T watchSession<T>(T Function(EditSession session) project) =>
      watch(configControllerProvider.select((s) => project(s.requireValue)));
}

/// Null-tolerant, for chrome that renders while the config loads.
final canDiscardChangesProvider = Provider<bool>(
  (ref) => ref.watch(
    configControllerProvider.select((s) => s.value?.canDiscard ?? false),
  ),
);

final isDirtyProvider = Provider<bool>(
  (ref) => ref.watch(
    configControllerProvider.select((s) => s.value?.isDirty ?? false),
  ),
);
