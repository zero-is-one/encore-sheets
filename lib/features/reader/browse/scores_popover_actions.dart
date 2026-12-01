part of 'scores_popover.dart';

/// Importing into the library and sharing selected scores.
extension _Actions on _ScoresPopoverState {
  Future<void> _import(ImportSource source) async {
    if (Restrictions.shared.locks(Restriction.importShare)) {
      return showAppToast(context, context.l10n.browseImportsLocked);
    }
    switch (source) {
      case ImportSource.scan:
        await ScanScreen.open(context);
      case ImportSource.catalog:
        await openCatalog();
      case ImportSource.files || ImportSource.cloud:
        await _imported(importFromFiles(context.l10n));
    }
  }

  /// Shares the PDFs of [ids] in one go.
  Future<void> _shareSelected(Set<int> ids) async {
    if (Restrictions.shared.locks(Restriction.importShare)) {
      return showAppToast(context, context.l10n.browseSharingLocked);
    }
    try {
      final scores = [for (final id in ids) scoreById(id)];
      await SharePlus.instance.share(
        ShareParams(
          files: [
            for (final s in scores)
              XFile.fromData(
                await scorePdfBytes(s),
                name: '${s.title}.pdf',
                mimeType: 'application/pdf',
              ),
          ],
          fileNameOverrides: [for (final s in scores) '${s.title}.pdf'],
        ),
      );
    } on Object catch (e) {
      if (mounted) showAppToast(context, context.l10n.browseShareFailed('$e'));
    }
  }

  /// Waits for [scores] to import, then opens the only one, or names how
  /// many were added.
  Future<void> _imported(Future<List<Score>> scores) async {
    final List<Score> added;
    try {
      added = await scores;
    } on Object catch (e) {
      if (mounted) {
        showAppToast(context, context.l10n.libraryImportFailed('$e'));
      }
      return;
    }
    if (!mounted || added.isEmpty) return;
    if (added.length == 1) return replaceReader(context, added.first);
    showAppToast(context, context.l10n.browseScoresAdded(added.length));
  }
}
