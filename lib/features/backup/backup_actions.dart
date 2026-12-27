import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app.dart';
import '../../core/known_problem.dart';
import '../../core/library/library.dart';
import '../../core/library/pick_files.dart';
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
import 'places/copy_zip.dart';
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
/// cancelled. [replace] is asked before a file called so is overwritten that
/// the save dialog didn't ask about.
Future<int?> createBackup({
  required bool audio,
  required bool settings,
  required bool bindings,
  required Future<bool> Function(String name) replace,
}) async {
  final name = Backups.fileName(DateTime.now());
  Future<int> write(File out) => Backups.writeFull(
    out,
    settings: settings,
    bindings: bindings,
    audio: audio,
  );
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    final at = await getSaveLocation(
      suggestedName: name,
      acceptedTypeGroups: const [_zip],
    );
    if (at == null) return null;
    var chosen = File(at.path);
    if (Platform.isWindows) {
      // Its save dialog leaves a name as it was typed.
      final zip = backupZip(chosen);
      if (zip.path != chosen.path &&
          zip.existsSync() &&
          !await replace(zip.uri.pathSegments.last)) {
        return null;
      }
      chosen = zip;
    }
    return Platform.isMacOS ? writeByWay(chosen, write) : write(chosen);
  }
  // Written to a file first, so a large library never sits in memory.
  final dir = await scratchFolder('backup');
  final out = File('${dir.path}${Platform.pathSeparator}$name');
  final bytes = await write(out);
  final shared = await shareFile(out.path, name, 'application/zip');
  return shared.status == ShareResultStatus.dismissed ? null : bytes;
}

/// [chosen], with ".zip" at the end unless its name ends as a backup's: only
/// those can be picked to restore ([pickBackup]).
File backupZip(File chosen) {
  final name = chosen.path.toLowerCase();
  return _zip.extensions!.any((e) => name.endsWith('.$e'))
      ? chosen
      : File('${chosen.path}.zip');
}

/// Thrown when a backup file couldn't be written over an earlier one, nor
/// that one put back: it's at [path] now.
class EarlierBackupMoved implements KnownProblem {
  const EarlierBackupMoved(this.path, this.cause);

  final String path;
  final Object cause;

  @override
  String toString() => 'EarlierBackupMoved: $path ($cause)';
}

/// Has [write] make a file in the temporary folder, then copies it into
/// [chosen], the one the user chose: a Mac lets the app write only that
/// one, and none beside it. One that was there stays until the new one is
/// made, and is put back when that can't be copied whole; when that fails
/// too, an [EarlierBackupMoved] says where it is. Returns its size.
Future<int> writeByWay(
  File chosen,
  Future<int> Function(File out) write,
) async {
  final dir = await scratchFolder('backup');
  try {
    final made = File('${dir.path}${Platform.pathSeparator}backup.zip');
    final bytes = await write(made);
    File? before;
    if (chosen.existsSync()) {
      // Not a temporary folder: it may be all that's left of it.
      before = await _aside(chosen);
    }
    try {
      await made.openRead().pipe(chosen.openWrite());
    } on Object catch (e) {
      if (before == null) {
        // Half a backup is none.
        if (chosen.existsSync()) chosen.deleteSync();
      } else {
        try {
          await before.openRead().pipe(chosen.openWrite());
        } on Object {
          throw EarlierBackupMoved(before.path, e);
        }
        _drop(before);
      }
      rethrow;
    }
    if (before != null) _drop(before);
    return bytes;
  } finally {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

/// Copies the backup file [chosen] to the documents folder, under a name
/// that's free there.
Future<File> _aside(File chosen) async {
  final docs = await getApplicationDocumentsDirectory();
  final name = chosen.uri.pathSegments.last.replaceFirst(
    RegExp(r'\.[^.]*$'),
    '',
  );
  File at(int n) => File(
    '${docs.path}${Platform.pathSeparator}'
    '$name (earlier${n == 1 ? '' : ' $n'}).zip',
  );
  var n = 1;
  while (at(n).existsSync()) {
    n++;
  }
  final to = at(n);
  try {
    return await chosen.copy(to.path);
  } on Object {
    // Half a copy, and [chosen] is still there.
    _drop(to);
    rethrow;
  }
}

/// Deletes [spare], no longer needed; left where it is when it can't be.
void _drop(File spare) {
  try {
    if (spare.existsSync()) spare.deleteSync();
  } on FileSystemException catch (e) {
    debugPrint('Could not delete ${spare.path}: $e');
  }
}

/// Asks for a backup file; null when cancelled.
Future<File?> pickBackup() async {
  final f = await pickFile(const [_zip]);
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
            replacing: ScoreMarks.keepTyped,
            replaced: () {
              ScoreMarks.clearCache(everything: true);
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

/// Reloads what's saved after a restore ([reloadSaved]), and reopens the
/// home screen on it in [navigator], the app's.
Future<void> reloadAfterRestore(NavigatorState navigator) async {
  await reloadSaved();
  await openRestored(navigator);
}

/// Reloads the library, marks, ink, preferences and pedal and MIDI
/// bindings from disk: as soon as a restore has replaced them, whatever is
/// on screen, or what's in memory could be saved over them.
Future<void> reloadSaved() async {
  PracticeTools.letGo();
  ScoreMarks.clearCache(everything: true);
  ScoreInk.clearCache(everything: true);
  // This device's accounts stay connected, whichever the backup had.
  CloudAccounts.shared.mergeRestored();
  CustomStamps.shared.reload();
  OwnPapers.shared.reload();
  AudioLibrary.reload();
  await Library.load();
  PrefsStore.load();
  MidiHub.shared.load();
  PracticeLog.shared.reload();
}

/// Reopens the home screen in [navigator], the app's, on the library a
/// restore put in place, once it's reloaded ([reloadSaved]).
Future<void> openRestored(NavigatorState navigator) async {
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
