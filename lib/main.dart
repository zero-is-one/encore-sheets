import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'core/library/library.dart';
import 'core/storage/app_storage.dart';
import 'core/storage/backup.dart';
import 'features/midi/midi_hub.dart';
import 'features/reader/settings/prefs_store.dart';
import 'features/sync/sync_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await pdfrxFlutterInitialize();
  await AppStorage.init();
  await Library.load();
  PrefsStore.load();
  // Moves a WebDAV password left in sync.json into secure storage.
  unawaited(SyncSettings.shared.ready);
  // MIDI devices: reconnects the ones used last time.
  MidiHub.shared.load();
  unawaited(MidiHub.shared.start());
  // A metadata snapshot a day, for Backup › Local snapshots.
  unawaited(Backups.dailySnapshot().catchError((Object _) {}));
  runApp(const EncoreApp());
}
