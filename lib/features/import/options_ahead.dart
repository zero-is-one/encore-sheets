import 'package:file_selector/file_selector.dart';
import 'package:flutter/widgets.dart';

import 'import_options.dart';
import 'job/import_units.dart';
import 'other_apps/other_app_actions.dart';
import 'widgets/import_options_dialog.dart';

/// Asks for the Import Settings of [files]; null if cancelled. Encore
/// packages alone skip them (none of them apply).
Future<ImportOptions?> askOptionsFor(
  BuildContext context,
  List<XFile> files,
) async => files.every((f) => ImportKind.of(f.name) == ImportKind.package)
    ? const ImportOptions()
    : await askImportOptions(context, files);

/// The Import Settings, asked before the files are downloaded: nobody waits
/// for hundreds of files only to be asked something.
class OptionsAhead {
  /// The choices; null while not asked.
  ImportOptions? options;

  /// Asks about [files], of which only the names are known. False if
  /// cancelled. Nothing is asked twice, nor what has to wait for the files:
  /// one score's settings show the title in it, and another app's backup
  /// has its own review.
  Future<bool> ask(BuildContext context, List<XFile> files) async {
    if (options != null ||
        files.any((f) => otherAppOf(f.name) != null) ||
        importUnits(files, joinImages: true).length < 2) {
      return true;
    }
    options = await askOptionsFor(context, files);
    return options != null;
  }
}
