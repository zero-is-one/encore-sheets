import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'core/build_info.dart';
import 'core/device_name.dart';
import 'core/library/library.dart';
import 'core/storage/app_storage.dart';
import 'core/storage/auto_backup.dart';
import 'core/theme/font_licenses.dart';
import 'features/ai/ai_store.dart';
import 'features/ai/mcp_server.dart';
import 'features/midi/midi_hub.dart';
import 'features/present/presenter.dart';
import 'features/reader/annotation/stamps/stamps.dart';
import 'features/reader/settings/general_settings.dart';
import 'features/reader/settings/prefs_store.dart';
import 'features/sync/local/section_stamper.dart';

// The second screen's engine entrypoint (Tools › Present), kept in the build.
export 'features/present/present_main.dart' show presentMain;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  await AppStorage.init();
  await BuildInfo.load();
  unawaited(DeviceName.load());
  await Library.load();
  PrefsStore.load();
  // Dates each part of a score as it's saved, for sync.
  SectionStamper.install();
  registerBravuraLicense();
  registerFontLicenses();
  // Full screen, over the clock and battery, unless Show status bar is on.
  GeneralSettings.shared.applySystemBars();
  // The assistant (MCP) server, if the user turned it on.
  AiStore.shared.load();
  unawaited(AiServer.shared.startIfEnabled());
  // MIDI devices: reconnects the ones used last time.
  MidiHub.shared.load();
  unawaited(MidiHub.shared.start());
  // Second screens (HDMI, USB-C, Cast) for Tools › Present.
  unawaited(Presenter.shared.attach());
  // Automatic backups, if turned on: one now if it's due, then checks
  // while the app stays open.
  unawaited(AutoBackup.shared.start());
  runApp(const EncoreApp());
}
