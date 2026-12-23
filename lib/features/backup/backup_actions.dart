import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app.dart';
import '../../core/library/library.dart';
import '../../core/pdf/open_documents.dart';
import '../../core/storage/backup.dart';
import '../../core/storage/library_lock.dart';
import '../import/cloud/cloud_accounts.dart';
import '../import/paper/own_papers.dart';
import '../logbook/practice_log.dart';
import '../midi/midi_hub.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/stamps/stamps.dart';
import '../reader/marks/score_marks.dart';
import '../reader/practice/practice_tools.dart';
import '../reader/search/page_text_index.dart';
import '../reader/settings/prefs_store.dart';
import '../reader/tabs/reader_tabs.dart';
import '../share/share_export.dart';
import 'places/backup_places.dart';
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
      audio: audio,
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
    audio: audio,
  );
  final shared = await shareFile(out.path, name, 'application/zip');
  return shared.status == ShareResultStatus.dismissed ? null : bytes;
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
    () => LibraryLock.run(() async {
      // Every PDF is replaced, and an open one can't be on Windows: the
      // reader behind this lets go of its own, and gets it back if this fails.
      final reopen = OpenDocuments.close();
      PageTextIndex.performing(OpenDocuments, true);
      try {
        await CloudAccounts.shared.through(
          () => Backups.restoreFile(
            file,
            settings: settings,
            bindings: bindings,
            replaced: () {
              // First: the preferences only keep favorites it has.
              CustomStamps.shared.reload();
              PrefsStore.load();
            },
          ),
        );
      } on Object {
        reopen();
        rethrow;
      } finally {
        PageTextIndex.performing(OpenDocuments, false);
      }
    }),
  ),
);

/// Reloads the library, marks, ink, preferences and pedal and MIDI
/// bindings from disk after a restore, and reopens the home screen on them
/// in [navigator], the app's.
Future<void> reloadAfterRestore(NavigatorState navigator) async {
  PracticeTools.letGo();
  ScoreMarks.clearCache();
  ScoreInk.clearCache();
  // This device's accounts stay connected, whichever the backup had.
  CloudAccounts.shared.mergeRestored();
  CustomStamps.shared.reload();
  OwnPapers.shared.reload();
  AudioLibrary.reload();
  await Library.load();
  PrefsStore.load();
  MidiHub.shared.load();
  PracticeLog.shared.reload();
  if (!navigator.mounted) return;
  // They go by the replaced library's ids.
  ReaderTabs.shared.reset();
  await navigator.pushAndRemoveUntil(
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
