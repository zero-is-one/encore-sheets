part of 'scores_popover.dart';

/// The Filters panel, and the library menu's Share score list….
extension _Actions on _ScoresPopoverState {
  /// Shares the list of the library's scores, in the order they're in here,
  /// or of the [shown] ones when it's narrowed.
  void _shareList(List<Score> shown) {
    final all = filterScores(
      query: '',
      sort: _view.sort,
      ascending: _view.ascending,
    );
    unawaited(
      shareScoreList(
        context,
        all,
        filtered: shown.isEmpty || shown.length == all.length ? null : shown,
      ),
    );
  }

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
        onEditCategories: switch (Library.shared.categoriesLibrary) {
          final lib? when !WindowMode.scoreWindow =>
            (uid) => showCategoriesDialog(
              context,
              lib.uid,
              pick: uid,
              startNew: uid == null,
            ),
          _ => null,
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
