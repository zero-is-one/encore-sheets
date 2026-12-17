import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/app_work.dart';
import '../../../core/l10n/l10n.dart';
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
    () => openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: l10n.importShelfBackup(app.label(l10n)),
          extensions: [app.extension],
          mimeTypes: const ['application/octet-stream'],
          uniformTypeIdentifiers: const ['public.data'],
        ),
      ],
    ),
  );
  if (file == null || !context.mounted) return;
  return showOtherAppFile(context, _read(file));
}

/// Reviews and imports the backup [file] (dropped or opened), after
/// warning if its app's import is experimental.
Future<void> importOtherAppFile(BuildContext context, XFile file) async {
  final app = otherAppOf(file.name) ?? OtherApp.mobileSheets;
  if (!await confirmExperimentalImport(context, app)) return;
  if (!context.mounted) return;
  return showOtherAppFile(context, _read(file));
}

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
  return switch (otherAppOf(file.name)) {
    OtherApp.forScore => openForScoreBackup(path, name: name),
    OtherApp.mobileSheets || null => openMobileSheetsBackup(path, name: name),
  };
}
