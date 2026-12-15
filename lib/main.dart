import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'core/build_info.dart';
import 'core/device_name.dart';
import 'core/library/library.dart';
import 'core/pdf/page_renders.dart';
import 'core/storage/app_storage.dart';
import 'core/storage/auto_backup.dart';
import 'core/theme/encore_colors.dart';
import 'core/theme/font_licenses.dart';
import 'features/ai/ai_store.dart';
import 'features/ai/mcp_server.dart';
import 'features/backup/cloud/cloud_background.dart';
import 'features/backup/cloud/cloud_backup.dart';
import 'features/backup/cloud/cloud_restore.dart';
import 'features/midi/midi_hub.dart';
import 'features/present/presenter.dart';
import 'features/reader/annotation/stamps/stamps.dart';
import 'features/reader/search/page_text_index.dart';
import 'features/reader/settings/general_settings.dart';
import 'features/reader/settings/prefs_store.dart';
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
  await Future.wait([
    pdfrxFlutterInitialize(),
    AppStorage.init().then((_) => Library.load()),
    BuildInfo.load(),
    PageRenders.shared.configure(),
  ]);
  PrefsStore.load();
  AutoBackup.shared.load();
  CloudBackup.shared.load();
  // PDFs still to come from a restore: their scores say so.
  CloudRestore.shared.load();
  // Dates each part of a score as it's saved, for sync.
  SectionStamper.install();
  registerBravuraLicense();
  registerFontLicenses();
  // Full screen, over the clock and battery, unless Show status bar is on.
  GeneralSettings.shared.applySystemBars();
  AiStore.shared.load();
  MidiHub.shared.load();
  runApp(const EncoreApp());
  WidgetsBinding.instance.addPostFrameCallback((_) => _startServices());
}

void _startServices() {
  unawaited(DeviceName.load());
  unawaited(Library.warmFiles(Library.shared.scores));
  // The assistant (MCP) server, if the user turned it on.
  unawaited(AiServer.shared.startIfEnabled());
  // MIDI devices: reconnects the ones used last time.
  unawaited(MidiHub.shared.start());
  // Second screens (HDMI, USB-C, Cast) for Tools › Present.
  unawaited(Presenter.shared.attach());
  // Score details › New window, where the platform has score windows.
  unawaited(ScoreWindows.shared.init());
  // Saves the bookmark and display edits score windows hand over.
  ScoreWindowLink.listen();
  // Reads the printed text of scores into the search index, in the
  // background.
  PageTextIndex.start();
  // Automatic backups, if turned on: one a minute after launch if it's
  // due, then checks while the app stays open.
  unawaited(AutoBackup.shared.start());
  // Cloud backups, and what a restore still has to download.
  CloudBackup.shared.start();
  unawaited(CloudBackground.start());
  unawaited(CloudRestore.shared.resume());
}
