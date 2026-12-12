import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/l10n/l10n.dart';
import 'mobilesheets/msb_source.dart';
import 'other_app.dart';
import 'widgets/other_app_import_dialog.dart';

/// The app whose backup [name] is, from its extension (null: none).
OtherApp? otherAppOf(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  for (final app in OtherApp.values) {
    if (app.extension == ext) return app;
  }
  return null;
}

/// Backups Encore can read now.
bool canReadBackup(OtherApp app) => app == OtherApp.mobileSheets;

/// Picks [app]'s backup file, then reviews and imports it. Apps whose
/// backups can't be read yet show stand-in figures.
Future<void> pickOtherAppBackup(BuildContext context, OtherApp app) async {
  if (!canReadBackup(app)) {
    return showOtherAppImport(context, OtherAppBackup.placeholder(app));
  }
  final file = await openFile(
    acceptedTypeGroups: [
      XTypeGroup(
        label: context.l10n.importOtherFileType,
        extensions: [app.extension],
        mimeTypes: const ['application/octet-stream'],
        uniformTypeIdentifiers: const ['public.data'],
      ),
    ],
  );
  if (file == null || !context.mounted) return;
  return importOtherAppFile(context, file);
}

/// Reviews and imports the backup [file] (picked, dropped or opened).
Future<void> importOtherAppFile(BuildContext context, XFile file) =>
    showOtherAppFile(context, _read(file));

Future<OtherAppBackup> _read(XFile file) async {
  var path = file.path;
  // Some pickers give bytes without a file to read from: save a copy.
  if (path.isEmpty || !File(path).existsSync()) {
    final dir = await (await getTemporaryDirectory()).createTemp('backup');
    path = '${dir.path}${Platform.pathSeparator}${file.name}';
    await file.saveTo(path);
  }
  final name = file.name.contains('.')
      ? file.name.substring(0, file.name.lastIndexOf('.'))
      : file.name;
  return openMobileSheetsBackup(path, name: name);
}
