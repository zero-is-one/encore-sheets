import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/app_work.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/library/pick_files.dart';
import 'forscore/fsb_source.dart';
import 'mobilesheets/msb_source.dart';
import 'other_app.dart';
import 'widgets/other_app_experimental.dart';
import 'widgets/other_app_import_dialog.dart';

/// The app whose backup [name] is, from its extension (null: none).
OtherApp? otherAppOf(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  for (final app in OtherApp.values) {
    if (app.extension == ext) return app;
  }
  return null;
}

/// Picks [app]'s backup file, then reviews and imports it.
Future<void> pickOtherAppBackup(BuildContext context, OtherApp app) async {
  if (!await confirmExperimentalImport(context, app)) return;
  if (!context.mounted) return;
  final l10n = context.l10n;
  final file = await AppWork.during(
    () => pickFile([
      XTypeGroup(
        label: l10n.importShelfBackup(app.label(l10n)),
        extensions: [app.extension],
        mimeTypes: const ['application/octet-stream'],
        uniformTypeIdentifiers: const ['public.data'],
      ),
    ], toImport: true),
  );
  if (file == null || !context.mounted) return;
  return showOtherAppFile(context, readOtherAppFile(file, chosen: app));
}

/// Reviews and imports the backup [file] (dropped or opened), after
/// warning if its app's import is experimental.
Future<void> importOtherAppFile(BuildContext context, XFile file) async {
  final app = otherAppOf(file.name) ?? OtherApp.mobileSheets;
  if (!await confirmExperimentalImport(context, app)) return;
  if (!context.mounted) return;
  return showOtherAppFile(context, readOtherAppFile(file));
}

/// Opens the backup [file], of the app its name tells or else the one
/// [chosen] (null: MobileSheets). A copy made of it, in [temp] (null: the
/// system's temporary folder), goes when its source is disposed of, or now
/// if it can't be opened: a backup can be gigabytes.
Future<OtherAppBackup> readOtherAppFile(
  XFile file, {
  OtherApp? chosen,
  Directory? temp,
}) async {
  var path = file.path;
  Directory? copy;
  // Some pickers give bytes without a file to read from: save a copy.
  if (path.isEmpty || !File(path).existsSync()) {
    copy = await (temp ?? await getTemporaryDirectory()).createTemp('backup');
    // Not under its own name: a cloud allows ones this device may not.
    path = '${copy.path}${Platform.pathSeparator}backup';
  }
  final name = file.name.contains('.')
      ? file.name.substring(0, file.name.lastIndexOf('.'))
      : file.name;
  try {
    if (copy != null) await file.saveTo(path);
    return await switch (otherAppOf(file.name) ?? chosen) {
      OtherApp.forScore => openForScoreBackup(
        path,
        name: name,
        temp: temp,
        copy: copy,
      ),
      OtherApp.mobileSheets ||
      null => openMobileSheetsBackup(path, name: name, temp: temp, copy: copy),
    };
  } on Object {
    await deleteTemporary(copy);
    rethrow;
  }
}
