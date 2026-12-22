import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../app.dart';
import '../../core/library/library.dart';
import '../../core/storage/backup.dart';
import '../ai/ai_store.dart';
import '../import/cloud/cloud_accounts.dart';
import '../import/paper/own_papers.dart';
import '../logbook/practice_log.dart';
import '../midi/midi_hub.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/stamps/stamps.dart';
import '../reader/marks/score_marks.dart';
import '../reader/practice/audio_library.dart';
import '../reader/settings/prefs_store.dart';
import '../share/share_export.dart';
import 'places/backup_places.dart';
import 'places/backup_upload.dart';
import 'places/library_restore.dart';

const _zip = XTypeGroup(
  label: 'Encore backup',
  extensions: ['zip', 'encorebackup'],
  mimeTypes: ['application/zip', 'application/octet-stream'],
  uniformTypeIdentifiers: ['public.zip-archive', 'public.data'],
);

/// Makes a full backup and saves it where the user chooses: a save dialog
/// on desktop, the share sheet (Files, Drive…) on tablets. Recordings and
/// practice tracks go in when [audio], app settings when [settings], pedal
/// and MIDI bindings when [bindings]. Returns its size, or null when
/// cancelled.
Future<int?> createBackup({
  required bool audio,
  required bool settings,
  required bool bindings,
}) async {
  bool include(String path) => audio || !isAudioFile(path);
  final name = Backups.fileName(DateTime.now());
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    final at = await getSaveLocation(
      suggestedName: name,
      acceptedTypeGroups: const [_zip],
    );
    if (at == null) return null;
    return Backups.writeFull(
      File(at.path),
      settings: settings,
      bindings: bindings,
      include: include,
    );
  }
  // Written to a file first, so a large library never sits in memory.
  final dir = Directory(
    '${(await getTemporaryDirectory()).path}${Platform.pathSeparator}backup',
  );
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  await dir.create(recursive: true);
  final out = File('${dir.path}${Platform.pathSeparator}$name');
  final bytes = await Backups.writeFull(
    out,
    settings: settings,
    bindings: bindings,
    include: include,
  );
  await shareFile(out.path, name, 'application/zip');
  return bytes;
}

/// Asks for a backup file; null when cancelled.
Future<File?> pickBackup() async {
  final f = await openFile(acceptedTypeGroups: const [_zip]);
  return f == null ? null : File(f.path);
}

/// Puts the backup file [file] in place of this library. Reload what's
/// read from storage afterwards ([reloadAfterRestore]).
Future<void> restoreBackupFile(
  File file, {
  bool settings = true,
  bool bindings = true,
}) => BackupPlaces.shared.hold(
  () => LibraryRestore.shared.replacedBy(
    () => Backups.restoreFile(file, settings: settings, bindings: bindings),
  ),
);

/// Reloads the library, marks, ink, preferences and pedal and MIDI
/// bindings from disk after a restore, and reopens the home screen on them.
Future<void> reloadAfterRestore(BuildContext context) async {
  ScoreMarks.clearCache();
  ScoreInk.clearCache();
  // This device's accounts stay connected, whichever the backup had.
  CloudAccounts.shared.mergeRestored();
  AiStore.shared.load();
  CustomStamps.shared.reload();
  OwnPapers.shared.reload();
  AudioLibrary.reload();
  await Library.load();
  PrefsStore.load();
  MidiHub.shared.load();
  PracticeLog.shared.reload();
  if (!context.mounted) return;
  await Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
    MaterialPageRoute<void>(builder: (_) => homeScreen()),
    (_) => false,
  );
}

/// Shown for a size still being measured: a symbol, like the units.
const backupSizePending = '…';

/// "2.3 MB"-style size, the number written for [locale] (e.g. "2,3 MB"
/// in German; English when null). Units stay symbols.
String formatBytes(int bytes, [String? locale]) {
  String n(double v, int digits) => NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: digits,
  ).format(v);
  if (bytes < 1024) return '${n(bytes.toDouble(), 0)} B';
  if (bytes < 1024 * 1024) return '${n(bytes / 1024, 0)} KB';
  if (bytes < 1024 * 1024 * 1024) return '${n(bytes / 1024 / 1024, 1)} MB';
  return '${n(bytes / 1024 / 1024 / 1024, 2)} GB';
}
