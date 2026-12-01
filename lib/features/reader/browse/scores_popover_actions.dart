part of 'scores_popover.dart';

/// Sharing selected scores.
extension _Actions on _ScoresPopoverState {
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
}
