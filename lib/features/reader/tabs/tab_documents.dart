import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/pdf/page_renders.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/score_document.dart';
import 'reader_tabs.dart';

/// Makes switching tabs instant: the PDFs of the tabs just left stay open
/// and the pages they showed stay drawn, so going back shows the page in
/// the first frame. A tab whose PDF isn't open has it opened first
/// ([ready]), with the tab being left still on screen, so the reader never
/// shows a loading frame in between.
///
/// At most [_most] are kept, the last ones left. They're let go of when
/// memory runs short, and before library files are replaced
/// ([Library.filesReplacing]): an open file can't be on Windows.
class TabDocuments with WidgetsBindingObserver {
  TabDocuments(this._tabs) {
    WidgetsBinding.instance.addObserver(this);
    _tabs.addListener(_tabsChanged);
    Library.filesReplacing = releaseAll;
  }

  static final shared = TabDocuments(ReaderTabs.shared);

  static const _most = 4;

  /// The longest a switch waits for a PDF to open.
  static const _patience = Duration(seconds: 1);

  final ReaderTabs _tabs;

  /// Oldest first.
  final _kept = <ReaderTab, ({int scoreId, VoidCallback release})>{};
  int _turn = 0;

  @visibleForTesting
  int get count => _kept.length;

  /// [tab] is being left, showing [score] on [pages] (1-based) of
  /// [document].
  void keep(ReaderTab tab, Score score, PdfDocument document, Set<int> pages) {
    release(tab);
    final open = scoreDocumentRef(score).resolveListenable();
    void held() {}
    open.addListener(held);
    // Replaced since (a page edit): not the one to keep.
    if (!identical(open.document, document)) return open.removeListener(held);
    PageRenders.shared.keep(tab, document, pages);
    _kept[tab] = (
      scoreId: score.id,
      release: () {
        PageRenders.shared.letGo(tab);
        open.removeListener(held);
      },
    );
    while (_kept.length > _most) {
      release(_kept.keys.first);
    }
  }

  void release(ReaderTab tab) => _kept.remove(tab)?.release();

  void releaseAll() {
    for (final tab in _kept.keys.toList()) {
      release(tab);
    }
  }

  /// Tabs closed, or showing another score now.
  void _tabsChanged() {
    for (final MapEntry(key: tab, :value) in _kept.entries.toList()) {
      if (tab.scoreId != value.scoreId || !_tabs.tabs.contains(tab)) {
        release(tab);
      }
    }
  }

  @override
  void didHaveMemoryPressure() => releaseAll();

  /// Runs [show] once [score]'s PDF is open: at once when it already is,
  /// or can't be. Asked again meanwhile, only the last one runs.
  void ready(Score score, VoidCallback show) {
    final turn = ++_turn;
    if (Library.fileChecked(score) && Library.isMissing(score)) return show();
    if (Library.fileChecked(score)) {
      final open = scoreDocumentRef(score).resolveListenable();
      if (open.document != null) return show();
    }
    unawaited(_open(score, turn, show));
  }

  Future<void> _open(Score score, int turn, VoidCallback show) async {
    void held() {}
    PdfDocumentListenable? open;
    var over = false;
    Future<void> load() async {
      if (!Library.fileChecked(score)) await Library.warmFiles([score]);
      // Too late: the reader opens it itself, and nothing would let go.
      if (over || turn != _turn || Library.isMissing(score)) return;
      open = scoreDocumentRef(score).resolveListenable()..addListener(held);
      await open!.load();
    }

    try {
      await load().timeout(_patience);
    } on Object {
      // Slow, or it won't open: the reader says so itself.
    }
    over = true;
    if (turn == _turn) {
      show();
      // Held until the new reader's first frame has hold of it.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => open?.removeListener(held),
      );
      WidgetsBinding.instance.scheduleFrame();
    } else {
      open?.removeListener(held);
    }
  }
}
