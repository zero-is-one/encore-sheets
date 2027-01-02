import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_work.dart';
import '../../core/l10n/friendly_error.dart';
import '../../core/l10n/l10n.dart';
import '../../core/library/coming_files.dart';
import '../../core/library/library_import.dart';
import '../../core/library/pdf_sources.dart';
import '../../core/library/pick_files.dart';
import '../../core/library/pick_pdf.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/widgets/app_toast.dart';
import '../reader/browse/browse_models.dart';
import 'cloud/google/google_drive_app.dart';
import 'import_options.dart';
import 'job/import_job.dart';
import 'job/import_report.dart';
import 'job/import_units.dart';
import 'options_ahead.dart';
import 'other_apps/other_app.dart';
import 'other_apps/other_app_actions.dart';
import 'paper/widgets/paper_dialog.dart';
import 'widgets/coming_files_view.dart';
import 'widgets/import_run_dialog.dart';

/// The scores an import added, and what to do next: [AfterImport.stay]
/// unless it added exactly one.
typedef Imported = ({List<Score> scores, AfterImport after});

const _none = (scores: <Score>[], after: AfterImport.stay);

XTypeGroup _packages(AppLocalizations l10n) => XTypeGroup(
  label: l10n.importFileTypePackages,
  extensions: const ['encorescore', 'encoresetlist'],
  mimeTypes: const ['application/zip', 'application/octet-stream'],
  uniformTypeIdentifiers: const ['public.zip-archive', 'public.data'],
);

/// Other apps' library backups (see `other_app_actions`).
XTypeGroup _backups(AppLocalizations l10n) => XTypeGroup(
  label: l10n.importOtherFileType,
  extensions: [for (final a in OtherApp.values) a.extension],
  mimeTypes: const ['application/octet-stream'],
  uniformTypeIdentifiers: const ['public.data'],
);

XTypeGroup _images(AppLocalizations l10n) => XTypeGroup(
  label: l10n.importFileTypeImages,
  extensions: ImportKind.imageExtensions.toList(),
  mimeTypes: const [
    'image/jpeg',
    'image/png',
    'image/tiff',
    'image/gif',
    'image/bmp',
    'image/webp',
  ],
  uniformTypeIdentifiers: const [
    'public.jpeg',
    'public.png',
    'public.tiff',
    'com.compuserve.gif',
    'com.microsoft.bmp',
    'org.webmproject.webp',
  ],
);

XTypeGroup _songSheets(AppLocalizations l10n) => XTypeGroup(
  label: l10n.importFileTypeSongSheets,
  extensions: ['txt', ...ImportKind.chordProExtensions],
  mimeTypes: const ['text/plain', 'application/octet-stream'],
  uniformTypeIdentifiers: const ['public.plain-text', 'public.data'],
);

/// MusicXML, MuseScore, ABC and LilyPond.
XTypeGroup _notation(AppLocalizations l10n) => XTypeGroup(
  label: l10n.importFileTypeNotation,
  extensions: ImportKind.notationExtensions.toList(),
  mimeTypes: const [
    'application/vnd.recordare.musicxml+xml',
    'application/vnd.recordare.musicxml',
    'application/xml',
    'text/xml',
    'text/vnd.abc',
    'text/x-lilypond',
    'text/plain',
    'application/zip',
    'application/octet-stream',
  ],
  uniformTypeIdentifiers: const [
    'public.xml',
    'public.plain-text',
    'public.zip-archive',
    'public.data',
  ],
);

XTypeGroup _word(AppLocalizations l10n) => XTypeGroup(
  label: l10n.importFileTypeWord,
  extensions: ImportKind.wordExtensions.toList(),
  mimeTypes: const [
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/octet-stream',
  ],
  uniformTypeIdentifiers: const [
    'org.openxmlformats.wordprocessingml.document',
    'public.data',
  ],
);

/// Asks for files (PDFs, images, song sheets, music notation, Word
/// documents, Encore packages), then imports them as [importFiles] does.
/// Nothing when cancelled. The picker starts in [initialDirectory] where
/// the platform allows it.
Future<Imported> importFromFiles(
  BuildContext context, {
  String? initialDirectory,
}) async {
  final l10n = context.l10n;
  final coming = await AppWork.during(
    () => pickFilesToImport([
      pdfFileType,
      _images(l10n),
      _songSheets(l10n),
      _notation(l10n),
      _word(l10n),
      _packages(l10n),
      _backups(l10n),
    ], initialDirectory: initialDirectory),
  );
  if (coming.names.isEmpty) return _none;
  if (!context.mounted) {
    coming.cancel();
    return _none;
  }
  return importComing(context, coming);
}

/// Picks files in Android's file picker, opened in Google Drive, then
/// imports them as [importFiles] does; the usual picker when that one
/// can't be opened. Nothing when cancelled.
Future<Imported> importFromGoogleDriveApp(BuildContext context) async {
  final ComingFiles? coming;
  try {
    coming = await AppWork.during(GoogleDriveApp.pick);
  } on GoogleDriveAppUnavailable {
    if (!context.mounted) return _none;
    return importFromFiles(context);
  }
  if (coming == null) return _none;
  if (!context.mounted) {
    coming.cancel();
    return _none;
  }
  return importComing(context, coming);
}

/// Imports files that may still be on their way, as [importFiles] does:
/// several are asked about meanwhile, then a window shows how many are
/// here. Says how many couldn't be read.
Future<Imported> importComing(BuildContext context, ComingFiles coming) async {
  final ahead = OptionsAhead();
  if (!await ahead.ask(context, coming.named) || !context.mounted) {
    coming.cancel();
    return _none;
  }
  final got = await waitForFiles(context, coming);
  if (got == null || !context.mounted) return _none;
  final files = got.nonNulls.toList();
  final failed = got.length - files.length;
  if (failed > 0) {
    showAppToastIn(
      Navigator.of(context, rootNavigator: true).overlay!,
      context.l10n.importIncomingUnreadable(failed),
    );
  }
  return importFiles(context, files, options: ahead.options);
}

/// Imports already-picked [files] (also from the cloud browser, and
/// those opened with, shared to or dropped on the app): asks for the Import Settings, then imports them one by one
/// with a progress dialog that ends with the results. Encore packages
/// alone skip the settings (none of them apply), as do files already asked
/// about ([options]).
Future<Imported> importFiles(
  BuildContext context,
  List<XFile> files, {
  ImportOptions? options,
}) async {
  // Another app's backup brings a whole library: it has its own review.
  final backups = [
    for (final f in files)
      if (otherAppOf(f.name) != null) f,
  ];
  for (final b in backups) {
    if (!context.mounted) return _none;
    await importOtherAppFile(context, b);
  }
  if (backups.isNotEmpty) {
    files = [
      for (final f in files)
        if (!backups.contains(f)) f,
    ];
  }
  if (files.isEmpty || !context.mounted) return _none;
  options ??= await askOptionsFor(context, files);
  if (options == null || !context.mounted) return _none;
  final units = importUnits(files, joinImages: options.joinImages);
  final l10n = context.l10n;
  final overlay = Navigator.of(context, rootNavigator: true).overlay;
  final job = ImportJob(units, options);
  final report = await runImportDialog(
    context,
    job,
    onUnseen: (r) => job.library.isReplaced
        ? _sayStopped(overlay, l10n)
        : _sayImported(overlay, l10n, r),
  );
  // What it added went with that library: another's scores have those ids.
  if (job.library.isReplaced) return _none;
  final added = report.added;
  return (
    scores: added,
    after: added.length == 1 ? options.after : AfterImport.stay,
  );
}

/// Says that a restore stopped an import.
void _sayStopped(OverlayState? overlay, AppLocalizations l10n) {
  if (overlay == null || !overlay.mounted) return;
  showAppToastIn(
    overlay,
    l10n.libraryImportFailed(friendlyError(l10n, const LibraryGone())),
    duration: undoToastDuration,
  );
}

/// Says how an import went whose dialog a link took away.
void _sayImported(
  OverlayState? overlay,
  AppLocalizations l10n,
  ImportReport r,
) {
  if (overlay == null || !overlay.mounted) return;
  final added = r.added;
  final whole = r.problems.isEmpty && !r.cancelled;
  if (whole && added.isNotEmpty) return showScoresAdded(overlay, l10n, added);
  final message = l10n.importResultsTitle(r.succeeded, r.total);
  if (added.isEmpty) {
    return showAppToastIn(overlay, message, duration: undoToastDuration);
  }
  showActionToastIn(
    overlay,
    message,
    action: l10n.browseShowAdded(added.length),
    onAction: () => ScoreBrowse.showJustAdded(added),
  );
}

/// Says how many scores an import [added], in [overlay], with a button that
/// opens the Scores list on just those.
void showScoresAdded(
  OverlayState? overlay,
  AppLocalizations l10n,
  List<Score> added,
) {
  if (overlay == null) return;
  showActionToastIn(
    overlay,
    l10n.browseScoresAdded(added.length),
    action: l10n.browseShowAdded(added.length),
    onAction: () => ScoreBrowse.showJustAdded(added),
  );
}

/// Asks which blank paper and how many pages, and makes a score of them.
/// Nothing when the popup is closed.
Future<Imported> createFromPaper(BuildContext context) async {
  final made = await askBlankPages(context);
  if (made == null) return _none;
  final score = await Library.shared.importPdf(
    made.pdf,
    fileName: '${made.title}.pdf',
    title: made.title,
    composer: '',
    pages: made.pages,
    source: const PdfSource(origin: PdfOrigin.paper),
  );
  return (scores: [score], after: AfterImport.open);
}
