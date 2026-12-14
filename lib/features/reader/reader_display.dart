part of 'reader_screen.dart';

/// Display options for [ReaderScreen] ([DisplayOptions]: the view, fit,
/// turn by, paper) and their card, opened by touching and holding the page
/// or from the Tools menu. The defaults ([DisplayOptions.shared]) serve every
/// score that doesn't override them ([ScoreDisplays]): a change on the
/// card shows at once and is saved.
mixin _DisplayOptions on State<ReaderScreen>, _PageTurns {
  @override
  DisplayOptions get _opts => ScoreDisplays.of(_current.id);

  /// Performance mode and auto-advance, for this reader only.
  final _session = ReaderSession();

  /// The display options card is open.
  bool _display = false;

  /// Turn by half page on a single page that fits the screen: the next
  /// page's top shows over this page's bottom first.
  @override
  bool get _halfView =>
      _opts.halfTurns && !_twoUp && !_scrollMode && !_tallPage;

  @override
  bool get _atSplits => _opts.turnBy == TurnBy.splits;

  /// Pages scroll vertically: the Scroll and Reflow views, and only those.
  bool get _scrollMode => _opts.reflow || _opts.continuous;

  /// One page at a time drawn as wide as the screen and taller than it:
  /// Fit width on a screen wider than the page's shape (sideways). Turns
  /// step down it before going to the next page.
  bool get _tallPage => _isTallPage(_opts, _currentAspect);

  /// The open score's document, as last shown ([_Body._body]).
  PdfDocument? _shownDocument;

  /// The page showing's width over height as it shows (cropped; whole
  /// while its crop is being edited).
  double get _currentAspect =>
      _aspectOf(_shownDocument, _marks, _page, cropped: !_editingCrop);

  bool get _editingCrop;

  /// Page [page]'s width over height as it shows in [document].
  @override
  double _aspectOf(
    PdfDocument? document,
    ScoreMarks marks,
    int page, {
    bool cropped = true,
  }) => document == null
      ? letterAspect
      : shownAspect(
          pageAspect(document, page),
          cropped ? marks.crops[page] : null,
        );

  bool _isTallPage(DisplayOptions opts, double aspect) {
    if (opts.twoUp ||
        opts.reflow ||
        opts.continuous ||
        opts.fit != FitMode.width) {
      return false;
    }
    final size = MediaQuery.sizeOf(context);
    return size.height > 0 && size.width / size.height > aspect;
  }

  /// The score view's fit, half-page and alternate turns.
  ScoreLayout _layout(ScoreMarks marks) =>
      _layoutFor(_opts, marks, _half, aspect: _currentAspect);

  @override
  ScoreLayout _layoutFor(
    DisplayOptions opts,
    ScoreMarks marks,
    bool half, {
    required double aspect,
  }) {
    final tall = _isTallPage(opts, aspect);
    final scroll = opts.reflow || opts.continuous;
    return ScoreLayout(
      fit: opts.fit,
      halfView: opts.halfTurns && !opts.twoUp && !scroll && !tall,
      half: half,
      alternate:
          opts.twoUp && GeneralSettings.shared.advance == PageAdvance.alternate,
      halfTurns: opts.halfTurns && (scroll || tall) && !opts.reflow,
      tallPage: tall,
      // Turn by Half page ignores the split lines: 50/50, every page.
      splitOf: opts.turnBy == TurnBy.splits ? marks.splitOf : null,
      stopsAt: opts.turnBy == TurnBy.splits ? marks.stopsAt : null,
    );
  }

  void _changedDisplay() {
    setState(() {
      if (_twoUp) _page -= _page % 2;
      _half = false;
    });
    PrefsStore.save();
    // A score window saves nothing: the main app saves it.
    ScoreDisplays.relay?.call(_current.id);
  }

  /// Display options changed in another window ([ScoreDisplays.received]).
  void _displayReceived() {
    if (!mounted) return;
    setState(() {
      if (_twoUp) _page -= _page % 2;
      _half = false;
    });
  }

  Widget _displayCard() => Positioned.fill(
    child: DisplayOptionsCard(
      // Its own for each setlist piece a turn moves on into.
      key: ValueKey(_current.id),
      options: DisplayOptions.shared,
      runsOn: _scrollMode || _tallPage,
      onChanged: _changedDisplay,
      onClose: () => setState(() => _display = false),
      score: (id: _current.id, title: _current.title),
    ),
  );
}
