import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'core/library/library.dart';
import 'core/storage/app_storage.dart';
import 'core/storage/backup.dart';
import 'features/midi/midi_hub.dart';
import 'features/present/presenter.dart';
import 'features/reader/settings/prefs_store.dart';

// The second screen's engine entrypoint (Tools › Present), kept in the build.
export 'features/present/present_main.dart' show presentMain;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  await AppStorage.init();
  await Library.load();
  PrefsStore.load();
  // MIDI devices: reconnects the ones used last time.
  MidiHub.shared.load();
  unawaited(MidiHub.shared.start());
  // Second screens (HDMI, USB-C, Cast) for Tools › Present.
  unawaited(Presenter.shared.attach());
  // A metadata snapshot a day, for Backup › Local snapshots.
  unawaited(Backups.dailySnapshot().catchError((Object _) {}));
  runApp(const EncoreApp());
}
