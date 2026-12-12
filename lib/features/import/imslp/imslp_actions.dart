import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/score.dart';
import '../import_actions.dart';
import '../import_options.dart';
import '../job/import_job.dart';
import '../job/import_units.dart';
import '../widgets/import_run_dialog.dart';
import 'imslp_api.dart';
import 'widgets/imslp_dialog.dart';

/// Finds a score on IMSLP and imports it with the details confirmed in
/// the popup (the remembered Import Settings decide duplicates and what
/// happens after). Nothing when the popup is closed.
Future<Imported> importFromImslp(
  BuildContext context, {
  ImslpApi? api,
  ImslpDownloader? download,
}) async {
  final pick = download == null
      ? await browseImslp(context, api: api)
      : await browseImslp(context, api: api, download: download);
  if (pick == null || !context.mounted) {
    return (scores: const <Score>[], after: AfterImport.stay);
  }
  final saved = ImportOptions.saved;
  final options = saved.copyWith(
    title: pick.title,
    groups: ImportGroups(
      composers: [if (pick.composer.isNotEmpty) pick.composer],
      genres: [if (pick.period.isNotEmpty) pick.period],
      tags: pick.tags,
      key: pick.key,
    ),
  );
  final file = XFile.fromData(
    pick.pdf,
    name: pick.fileName,
    path: pick.fileName,
    mimeType: 'application/pdf',
  );
  final job = ImportJob([
    ImportUnit(ImportKind.pdf, [file]),
  ], options);
  final report = await runImportDialog(context, job);
  final added = report.added;
  return (
    scores: added,
    after: added.length == 1 ? options.after : AfterImport.stay,
  );
}
