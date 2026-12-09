part of 'reader_screen.dart';

/// The reader's tabs (see [ReaderTabs]): the tab bar above the toolbar,
/// switching, closing and opening tabs. A tab keeps the page it was left
/// on; switching shows its score in place of this one, as a browser does.
extension _TabActions on _ReaderScreenState {
  /// The tab bar shows over the toolbar (not in reflow, whose bar is its
  /// own).
  bool get _tabsShown => ReaderTabs.shared.barShown && !_opts.reflow;

  /// How much lower the toolbar's popovers hang for the tab bar.
  double get _tabsHeight => _tabsShown ? ReaderTabBar.height : 0;

  /// The tabs changed: the bar redraws itself, so the reader builds again
  /// only when the bar appears or goes (the popovers hang lower under it).
  void _tabsChanged() {
    final shown = ReaderTabs.shared.barShown;
    if (shown == _tabBarWas) return;
    _tabBarWas = shown;
    _libraryChanged();
  }

  Widget? _tabBar() => _tabsShown
      ? ReaderTabBar(
          tabs: ReaderTabs.shared,
          onSelect: _selectTab,
          onClose: _closeTab,
          onAdd: _addTab,
        )
      : null;

  /// Remembers this reader's page in its tab, so switching back finds it.
  void _keepTabPage() {
    final tab = _tab;
    if (tab != null && tab.scoreId == _current.id) tab.page = _page;
  }

  void _selectTab(int index) {
    final tabs = ReaderTabs.shared;
    if (index == tabs.active) return;
    _keepTabPage();
    tabs.select(index);
    showTab(context, tabs.current!);
  }

  void _closeTab(int index) {
    _keepTabPage();
    final tabs = ReaderTabs.shared;
    if (tabs.close(index)) showTab(context, tabs.current!);
  }

  /// The tab bar's +: a blank tab, named "New tab", with the search panel
  /// open below it to pick what goes in it (this score shows meanwhile).
  void _addTab() {
    _keepTabPage();
    openInNewTab(
      context,
      _current,
      setlist: widget.setlist,
      slot: widget.setlist == null ? null : _pieceSlot,
      page: _page,
      blank: true,
    );
  }

  /// Opens [score] in a new tab: the open score on this page (and in its
  /// setlist), any other where it was left.
  void _newTab(Score score) {
    _keepTabPage();
    final here = score.id == _current.id;
    openInNewTab(
      context,
      score,
      setlist: here ? widget.setlist : null,
      slot: here && widget.setlist != null ? _pieceSlot : null,
      page: here ? _page : null,
    );
  }

  /// Opens [score] in a new tab on its first page (a Scores row's ⋯ ›
  /// Open in new tab).
  void _newTabFromStart(Score score) {
    _keepTabPage();
    openInNewTab(context, score, page: 0);
  }

  /// Opens [setlist] in a new tab on its first score (a Setlists row's ⋯ ›
  /// Open in new tab).
  void _newSetlistTab(Setlist setlist) {
    final entries = setlist.availableEntries;
    if (entries.isEmpty) return;
    final first = entries.first;
    _keepTabPage();
    openInNewTab(
      context,
      first.score,
      setlist: setlist,
      slot: first.slot,
      page: 0,
    );
  }
}
