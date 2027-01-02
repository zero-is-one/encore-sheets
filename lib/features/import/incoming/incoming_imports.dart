import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/coming_files.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/unsaved_work.dart';
import '../../../core/widgets/app_toast.dart';
import '../../reader/reader_screen.dart';
import '../../reader/settings/app_prefs.dart';
import '../../report/problem_messages.dart';
import '../import_actions.dart';
import '../import_options.dart';
import '../job/import_units.dart';
import '../other_apps/other_app_actions.dart';
import 'incoming_files.dart';

/// Imports the files other apps send (see [IncomingFiles]), over whatever
/// is open, the same way as files picked in the Import menu. One import at
/// a time: files that arrive during one wait for it to finish.
class IncomingImports {
  IncomingImports(
    this.navigator, {
    this.importer = importFiles,
    this.comingImporter = importComing,
    this.opener = _openReader,
  });

  final GlobalKey<NavigatorState> navigator;

  /// Replaced in tests.
  final Future<Imported> Function(BuildContext context, List<XFile> files)
  importer;
  final Future<Imported> Function(BuildContext context, ComingFiles coming)
  comingImporter;
  final void Function(NavigatorState navigator, Score score, bool details)
  opener;

  /// Several files opened together can arrive one by one (Windows starts
  /// the app once for each): wait this long for the rest.
  static const gather = Duration(milliseconds: 400);

  final _files = IncomingFiles.shared;
  bool _busy = false;
  bool _disposed = false;

  void start() {
    _files.listen(() => unawaited(_drain()));
    // What the app was started with, once it shows.
    _nextFrame();
  }

  void dispose() {
    _disposed = true;
    _files.stop();
  }

  void _nextFrame() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_drain()));

  /// Everything that has arrived, and what follows close behind.
  Future<IncomingBatch> _take() async {
    var batch = await _files.take();
    if (batch.files.isEmpty && batch.failed == 0) return batch;
    while (true) {
      await Future<void>.delayed(gather);
      final more = await _files.take();
      if (more.files.isEmpty && more.failed == 0) return batch;
      batch = (
        files: [...batch.files, ...more.files],
        failed: batch.failed + more.failed,
      );
    }
  }

  Future<void> _drain() async {
    if (_busy) return;
    _busy = true;
    try {
      while (!_disposed) {
        if (await _files.takeComing() case final coming?) {
          await _importComing(coming);
          continue;
        }
        final batch = await _take();
        if (batch.files.isEmpty && batch.failed == 0) return;
        try {
          // Not the context of the screen or dialog on top: that one may
          // close by itself meanwhile, and the import would end with it.
          final state = navigator.currentState;
          if (state != null && state.mounted) {
            await _import(
              state,
              state.context,
              [for (final f in batch.files) f.name],
              failed: batch.failed,
              (context) => importer(context, batch.files),
            );
          }
        } finally {
          await _files.done(batch.files);
        }
      }
    } finally {
      _busy = false;
    }
  }

  /// Imports files still being copied (the import says which it can't read).
  Future<void> _importComing(ComingFiles coming) async {
    try {
      final state = navigator.currentState;
      final names = coming.names.where((n) => n.isNotEmpty).toList();
      if (state != null && state.mounted) {
        await _import(
          state,
          state.context,
          names,
          failed: names.isEmpty ? coming.names.length : 0,
          (context) => comingImporter(context, coming),
        );
      }
    } finally {
      // Not imported after all (locked, or nothing the app reads).
      if (!coming.ended) coming.cancel();
      await _files.done([...?(await coming.files)?.nonNulls]);
    }
  }

  /// Imports files called [names] with [run]; [failed] more couldn't be read.
  Future<void> _import(
    NavigatorState state,
    BuildContext context,
    List<String> names,
    Future<Imported> Function(BuildContext context) run, {
    required int failed,
  }) async {
    final l10n = context.l10n;
    // [context] is the navigator's own, with no overlay around it.
    void toast(String message) {
      if (state.overlay case final overlay? when state.mounted) {
        showAppToastIn(overlay, message);
      }
    }

    if (Restrictions.shared.locks(Restriction.importShare)) {
      return toast(l10n.browseImportsLocked);
    }
    if (names.isEmpty) {
      return toast(l10n.importIncomingUnreadable(failed));
    }
    if (!names.any(_importable)) {
      return toast(l10n.importIncomingUnsupported(names.length));
    }
    if (failed > 0) toast(l10n.importIncomingUnreadable(failed));
    final wasEmpty = Library.shared.scores.isEmpty;
    final Imported imported;
    try {
      imported = await run(context);
    } on Object catch (e, stack) {
      return showProblemToast(
        state.overlay,
        'importing files sent to the app',
        e,
        stack,
        l10n.libraryImportFailed,
      );
    }
    if (_disposed || !state.mounted) return;
    final (scores: added, :after) = imported;
    if (added.length == 1 && after != AfterImport.stay) {
      return opener(state, added.first, after == AfterImport.details);
    }
    if (state.overlay case final overlay? when added.isNotEmpty) {
      showScoresAdded(overlay, l10n, added);
    }
    // The welcome screen has nothing left to ask.
    if (wasEmpty) {
      final library = Library.shared;
      final first =
          library.visibleScores.firstOrNull ?? library.scores.firstOrNull;
      if (first != null) opener(state, first, false);
    }
  }

  static bool _importable(String name) =>
      ImportKind.importable.contains(extensionOf(name)) ||
      otherAppOf(name) != null;

  /// The reader is the home screen: it replaces everything open.
  /// Saves what's open first, as this takes it away; if that fails, it
  /// stays, and the score waits in the library.
  static Future<void> _openReader(
    NavigatorState state,
    Score score,
    bool details,
  ) async {
    if (UnsavedWork.save() case final saving?) {
      if (!await saving || !state.mounted) return;
    }
    unawaited(
      state.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => ReaderScreen(score: score, details: details),
        ),
        (_) => false,
      ),
    );
  }
}
