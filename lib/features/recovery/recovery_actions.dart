import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/error_log.dart';
import '../../core/storage/library_recovery.dart';
import '../../core/system_share.dart';
import '../share/share_export.dart';

/// Saves the damaged database where the user chooses: a save dialog on
/// desktop, the share sheet on tablets. False when cancelled.
Future<bool> saveDamagedFile() async {
  const name = 'Encore damaged library.zip';
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    final at = await getSaveLocation(
      suggestedName: name,
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Zip',
          extensions: ['zip'],
          uniformTypeIdentifiers: ['public.zip-archive'],
        ),
      ],
    );
    if (at == null) return false;
    await LibraryRecovery.saveDamaged(File(at.path));
    return true;
  }
  final dir = await getTemporaryDirectory();
  final out = File('${dir.path}${Platform.pathSeparator}$name');
  await LibraryRecovery.saveDamaged(out);
  await shareFile(out.path, name, 'application/zip');
  return true;
}

/// Hands the error log to the share sheet.
Future<void> shareErrorLog(String subject) =>
    systemShare(ShareParams(subject: subject, text: ErrorLog.report()));
