import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'core/build_info.dart';
import 'core/device_id.dart';
import 'core/device_name.dart';
import 'core/error_log.dart';
import 'core/library/library.dart';
import 'core/pdf/page_renders.dart';
import 'core/storage/daily_snapshot.dart';
import 'core/storage/library_recovery.dart';
import 'core/storage/save_reserve.dart';
import 'core/text_reader/text_reader_licenses.dart';
import 'core/theme/encore_colors.dart';
import 'core/theme/font_licenses.dart';
import 'core/unsaved_work.dart';
import 'features/ai/ai_store.dart';
import 'features/ai/mcp_server.dart';
import 'features/backup/places/backup_background.dart';
import 'features/backup/places/backup_places.dart';
import 'features/backup/places/copy_zip.dart';
import 'features/backup/places/library_restore.dart';
import 'features/ensemble/shared/shared_scores.dart';
import 'features/home_widget/setlist_widget.dart';
import 'features/midi/midi_hub.dart';
import 'features/present/presenter.dart';
import 'features/reader/annotation/stamps/stamps.dart';
import 'features/reader/annotation/stylus/pen_hover.dart';
import 'features/reader/annotation/stylus/pencil_gestures.dart';
import 'features/reader/marks/button_files.dart';
import 'features/reader/search/page_text_index.dart';
import 'features/reader/settings/general_settings.dart';
import 'features/reader/settings/prefs_store.dart';
import 'features/reader/tabs/reader_tabs.dart';
import 'features/recovery/recovery_app.dart';
import 'features/sync/local/section_stamper.dart';
import 'features/windows/score_window_link.dart';
import 'features/windows/score_window_main.dart';
import 'features/windows/score_windows.dart';

// The second screen's engine entrypoint (Tools › Present), kept in the build.
export 'features/present/present_main.dart' show presentMain;

/// A score window's engine entrypoint (score details › New window): the
/// native window passes the score's uid and page. It lives here, in the
/// main library, because macOS and Windows can only pick an entrypoint
/// by name from it.
@pragma('vm:entry-point')
Future<void> scoreWindowMain(List<String> args) => runScoreWindow(args);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorLog.install();
  // Score windows and Present run engines of their own that share PDFium
  // in this process: every engine takes turns with it.
  Pdfrx.useProcessWidePdfiumGate = true;
  // Paint immediately. No reader, deep links or writes until the complete
  // library is available, including setlist membership and restored prefs.
  runApp(
    const ColoredBox(
      color: EncoreColors.night,
      child: Center(
        child: CircularProgressIndicator(color: EncoreColors.amber),
      ),
    ),
  );
  LibraryRecovery.backups = recoveryCopies;
  final (failure, _, _, _) = await (
    LibraryRecovery.open(),
    _guard('starting PDFium', pdfrxFlutterInitialize),
    _guard('reading the version', BuildInfo.load),
    _guard('sizing the page cache', PageRenders.shared.configure),
  ).wait;
  if (failure == null) {
    await _startApp();
    return;
  }
  // The library didn't open: show the way back instead.
  await _guard('reading the look', PrefsStore.loadLook);
  runApp(RecoveryApp(failure: failure, onOpened: () => unawaited(_startApp())));
}

/// Runs one step of launch: if it fails, it's logged and launch goes on
/// without it, never left on the spinner.
Future<void> _guard(String what, FutureOr<void> Function() step) async {
  try {
    await step();
  } on Object catch (e, stack) {
    ErrorLog.record(what, e, stack);
  }
}

/// Starts the app, once the library is open.
Future<void> _startApp() async {
  await _guard('checking the device id', DeviceId.load);
  await _guard('reading preferences', PrefsStore.load);
  await _guard('reading the backup settings', BackupPlaces.shared.load);
  // PDFs still to come from a restore: their scores say so.
  await _guard('reading what a restore has left', LibraryRestore.shared.load);
  // Dates each part of a score as it's saved, for sync.
  SectionStamper.install();
  registerBravuraLicense();
  registerFontLicenses();
  registerTextReaderLicenses();
  // Full screen, over the clock and battery, unless Show status bar is on.
  GeneralSettings.shared.applySystemBars();
  await _guard('reading the assistant settings', AiStore.shared.load);
  await _guard('reading the MIDI settings', MidiHub.shared.load);
  runApp(const EncoreApp());
  WidgetsBinding.instance.addPostFrameCallback((_) => _startServices());
}

void _startServices() {
  // Room set aside for saving, should the device fill up.
  unawaited(SaveReserve.make());
  unawaited(DeviceName.load());
  // Closing the app saves what's still open, on a computer.
  unawaited(UnsavedWork.saveOnExit());
  // Scores a leader shared, if the app was closed before the session ended.
  unawaited((SharedScores.shared..onGone = ReaderTabs.shared.forget).load());
  unawaited(Library.warmFiles(Library.shared.scores));
  // The assistant (MCP) server, if the user turned it on.
  unawaited(AiServer.shared.startIfEnabled());
  // MIDI devices: reconnects the ones used last time.
  unawaited(MidiHub.shared.start());
  // Second screens (HDMI, USB-C, Cast) for Tools › Present.
  unawaited(Presenter.shared.attach());
  // Score details › New window, where the platform has score windows.
  unawaited(ScoreWindows.shared.init());
  // The Apple Pencil's double-tap and squeeze.
  unawaited(PencilGestures.shared.init());
  PenHover.shared.init();
  // Saves the bookmark and display edits score windows hand over.
  ScoreWindowLink.listen();
  // The home screen widget, Today's setlist.
  SetlistWidget.shared.start();
  // Reads the printed text of scores into the search index, in the
  // background.
  PageTextIndex.start();
  // Files of "Open file" buttons that are gone.
  unawaited(_guard('clearing old button files', ButtonFiles.clearUnused));
  // A snapshot a day, after checking the library for damage.
  DailySnapshot.start();
  // Saves changes to each backup place, and what a restore still has to
  // download.
  BackupPlaces.shared.start();
  unawaited(BackupBackground.start());
  unawaited(LibraryRestore.shared.resume());
}
