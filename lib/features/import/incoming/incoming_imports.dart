import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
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
    this.opener = _openReader,
  });

  final GlobalKey<NavigatorState> navigator;

  /// Replaced in tests.
  final Future<Imported> Function(BuildContext context, List<XFile> files)
  importer;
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
        final batch = await _take();
        if (batch.files.isEmpty && batch.failed == 0) return;
        try {
          // Looked up now: the screen may have changed meanwhile.
          final state = navigator.currentState;
          final context = state == null ? null : _topContext(state);
          if (state != null && context != null && context.mounted) {
            await _import(state, context, batch);
          }
        } finally {
          await _files.done(batch.files);
        }
      }
    } finally {
      _busy = false;
    }
  }

  /// Inside the screen or dialog on top, where dialogs and toasts find
  /// their navigator and overlay.
  static BuildContext? _topContext(NavigatorState state) {
    Route<Object?>? top;
    state.popUntil((route) {
      top = route;
      return true;
    });
    final route = top;
    return route is ModalRoute ? route.subtreeContext : null;
  }

  Future<void> _import(
    NavigatorState state,
    BuildContext context,
    IncomingBatch batch,
  ) async {
    final l10n = context.l10n;
    // The dialogs' own context may go meanwhile; the app's overlay stays.
    void toast(String message) {
      if (state.overlay case final overlay? when state.mounted) {
        showAppToastIn(overlay, message);
      }
    }

    if (Restrictions.shared.locks(Restriction.importShare)) {
      return toast(l10n.browseImportsLocked);
    }
    if (batch.files.isEmpty) {
      return toast(l10n.importIncomingUnreadable(batch.failed));
    }
    if (!batch.files.any((f) => _importable(f.name))) {
      return toast(l10n.importIncomingUnsupported(batch.files.length));
    }
    if (batch.failed > 0) toast(l10n.importIncomingUnreadable(batch.failed));
    final wasEmpty = Library.shared.scores.isEmpty;
    final Imported imported;
    try {
      imported = await importer(context, batch.files);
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
