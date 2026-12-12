part of 'scores_popover.dart';

/// The Filters panel.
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
        categories: Library.shared.visibleCategories,
        onManageCategories: switch (Library.shared.categoriesLibrary) {
          final lib? => () => showCategoriesDialog(context, lib.uid),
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
}

/// A row's ⋯ menu actions.
extension _RowMenu on _ScoresPopoverState {
  /// A row's ⋯ › Duplicate: a copy of [s] joins the library, named
  /// "<title> copy".
  Future<void> _duplicate(Score s) async {
    final l10n = context.l10n;
    try {
      await duplicateScore(s, title: l10n.scoreCopyTitle(s.title));
    } on Object catch (e) {
      if (!mounted) return;
      showAppToast(context, l10n.browseDuplicateFailed(friendlyError(l10n, e)));
    }
  }
}
