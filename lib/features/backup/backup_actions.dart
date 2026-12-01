import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../core/library/library.dart';
import '../logbook/practice_log.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/stamps/stamps.dart';
import '../reader/marks/score_marks.dart';
import '../reader/settings/prefs_store.dart';
import '../share/share_export.dart';

const _zip = XTypeGroup(
  label: 'Encore backup',
  extensions: ['zip', 'encorebackup'],
  mimeTypes: ['application/zip', 'application/octet-stream'],
  uniformTypeIdentifiers: ['public.zip-archive', 'public.data'],
);

/// Saves [zip] where the user chooses: a save dialog on desktop, the
/// share sheet (Files, Drive…) on tablets. False when cancelled.
Future<bool> saveBackup(Uint8List zip) async {
  final d = DateTime.now();
  final name =
      'Encore backup ${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}.zip';
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    final at = await getSaveLocation(
      suggestedName: name,
      acceptedTypeGroups: const [_zip],
    );
    if (at == null) return false;
    await File(at.path).writeAsBytes(zip, flush: true);
    return true;
  }
  await shareBytes(zip, name, 'application/zip');
  return true;
}

/// Asks for a backup file; null when cancelled.
Future<Uint8List?> pickBackup() async {
  final f = await openFile(acceptedTypeGroups: const [_zip]);
  return f?.readAsBytes();
}

/// Reloads the library, marks, ink and preferences from disk after a
/// restore, and reopens the home screen on them.
Future<void> reloadAfterRestore(BuildContext context) async {
  ScoreMarks.clearCache();
  ScoreInk.clearCache();
  CustomStamps.shared.reload();
  await Library.load();
  PrefsStore.load();
  PracticeLog.shared.reload();
  if (!context.mounted) return;
  await Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
    MaterialPageRoute<void>(builder: (_) => homeScreen()),
    (_) => false,
  );
}

/// "2.3 MB"-style size.
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}
