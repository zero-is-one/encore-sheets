part of 'scores_popover.dart';

/// Sharing selected scores, and the Filters panel.
extension _Actions on _ScoresPopoverState {
  /// The Filters panel over the popover, [size] in size; [matching]
  /// scores pass the filters and search.
  List<Widget> _filterDrawer(Size size, int matching) {
    final l10n = context.l10n;
    return filterDrawerLayer(
      panel: size,
      sections: scoreFilterSections(
        l10n: l10n,
        scores: Library.shared.visibleScores,
        filters: _view.filters,
        onChange: _setFilters,
        groups: Library.shared.visibleTagGroups,
        onManageGroups: switch (Library.shared.tagGroupsLibrary) {
          final lib? => () => showTagGroupsDialog(context, lib.uid),
          null => null,
        },
      ),
      active: scoreActiveFilters(
        l10n: l10n,
        filters: _view.filters,
        onChange: _setFilters,
      ),
      showLabel: l10n.browseFilterShowScores(matching),
      onReset: _view.filters.isEmpty
          ? null
          : () => _setFilters(ScoreFilters.none),
      onClose: _closeFilters,
    );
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
}
