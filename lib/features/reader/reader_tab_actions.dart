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

  /// The bar's height without the tabs: reflow has a bar of its own.
  double get _barHeight =>
      _opts.reflow ? ReflowBar.height : ReaderTopBar.heightIn(context);

  /// Where things hang under the bar and its tabs, below the safe area.
  double get _underBar => _barHeight + 6 + _tabsHeight;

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

  /// The reader's first frame is up: its tab shows it, and the library,
  /// MIDI and the Logbook hear that the score was opened.
  void _arrived() {
    // After the first frame: the reader this one replaces still listens.
    _tab = ReaderTabs.shared.showing(
      widget.score,
      setlist: _setlist,
      slot: _setlist == null ? null : _slot,
      page: _page,
      // Opened on a popover (a blank tab's search): nothing picked yet.
      keepBlank: widget.pop != null,
    );
    // This reader has its PDF open itself now.
    TabDocuments.shared.release(_tab!);
    // Patch changes and the like, on every open (setlist moves too).
    MidiHub.shared.scoreOpened(_current.id);
    // One save and (at most) one rebuild for the lot.
    final library = Library.shared;
    library.batch(() {
      // A setlist's pieces don't become recent scores.
      library.opened(_current.id, recent: _setlist == null);
      if (_setlist case final l?) {
        library.play(l.id, _pieceSlot + 1);
      } else {
        library.closeSetlist();
      }
    });
    if (widget.continuing) _announceArrival();
    _logPractice(view: true);
  }

  /// Remembers this reader's page in its tab, so switching back finds it.
  void _keepTabPage() {
    final tab = _tab;
    if (tab != null && tab.scoreId == _current.id) tab.page = _page;
  }

  /// Leaving this tab for another: its page is remembered, and kept ready
  /// for coming back ([TabDocuments]).
  void _leaveTab() {
    _keepTabPage();
    final tab = _tab;
    final document = _shownDocument;
    if (tab == null || document == null || tab.scoreId != _current.id) return;
    TabDocuments.shared.keep(tab, _current, document, {
      _page + 1,
      if (_twoUp) _page + 2,
    });
  }

  /// Runs [go] once [tab]'s PDF is open, this tab showing meanwhile.
  void _whenTabReady(ReaderTab tab, VoidCallback go) {
    final score = tab.score;
    if (score == null) return go();
    TabDocuments.shared.ready(score, () {
      if (mounted && _mayLeave) go();
    });
  }

  void _selectTab(int index) {
    if (_askFirst(() => _selectTab(index))) return;
    final tabs = ReaderTabs.shared;
    final tab = tabs.tabs[index];
    _whenTabReady(tab, () {
      // Its score may be gone, and the tabs may have changed while it
      // opened.
      tabs.dropDead();
      final at = tabs.tabs.indexOf(tab);
      if (at < 0 || at == tabs.active) return;
      _leaveTab();
      tabs.select(at);
      showTab(context, tab);
    });
  }

  void _closeTab(int index) {
    final tabs = ReaderTabs.shared;
    final closing = tabs.tabs[index];
    // Never on to a tab with nothing to show.
    tabs.dropDead();
    index = tabs.tabs.indexOf(closing);
    if (index < 0) return;
    if (index != tabs.active || tabs.tabs.length < 2) {
      _keepTabPage();
      tabs.close(index);
      return;
    }
    if (_askFirst(() => _closeTab(index))) return;
    final next = index + 1 < tabs.tabs.length ? index + 1 : index - 1;
    _whenTabReady(tabs.tabs[next], () {
      if (!identical(tabs.current, closing)) return;
      _keepTabPage();
      if (tabs.close(tabs.active)) showTab(context, tabs.current!);
    });
  }

  /// Opens [score] in a new tab once its PDF is open.
  void _openTab(Score score, {Setlist? setlist, int? slot, int? page}) =>
      TabDocuments.shared.ready(score, () {
        if (!mounted || !_mayLeave) return;
        _leaveTab();
        openInNewTab(context, score, setlist: setlist, slot: slot, page: page);
      });

  /// The tab bar's +: a blank tab, named "New tab", with the search panel
  /// open below it to pick what goes in it (this score shows meanwhile).
  void _addTab() {
    if (_askFirst(_addTab)) return;
    _leaveTab();
    openInNewTab(
      context,
      _current,
      setlist: _setlist,
      slot: _setlist == null ? null : _pieceSlot,
      page: _page,
      blank: true,
    );
  }

  /// Opens [score] in a new tab, on its own (never in this tab's
  /// setlist): the open score on this page, any other where it was left.
  void _newTab(Score score) =>
      _openTab(score, page: score.id == _current.id ? _page : null);

  /// Opens [score] in a new tab on its first page (a Scores row's ⋯ ›
  /// Open in tab).
  void _newTabFromStart(Score score) => _openTab(score, page: 0);

  /// Opens [setlist] in a new tab on its first score (a Setlists row's ⋯ ›
  /// Open in tab).
  void _newSetlistTab(Setlist setlist) {
    final first = setlist.firstEntry;
    if (first == null) return;
    _openTab(first.score, setlist: setlist, slot: first.slot, page: 0);
  }
}
