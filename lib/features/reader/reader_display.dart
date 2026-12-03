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

  /// Pages scroll vertically: the Scroll and Reflow views, and only those.
  bool get _scrollMode => _opts.reflow || _opts.continuous;

  /// One page at a time drawn as wide as the screen and taller than it:
  /// Fit width on a screen wider than a page's shape (sideways). Turns
  /// step down it before going to the next page.
  bool get _tallPage => _isTallPage(_opts);

  bool _isTallPage(DisplayOptions opts) {
    if (opts.twoUp ||
        opts.reflow ||
        opts.continuous ||
        opts.fit != FitMode.width) {
      return false;
    }
    final size = MediaQuery.sizeOf(context);
    return size.width / size.height > ScorePage.aspectRatio;
  }

  /// The score view's fit, half-page and alternate turns.
  ScoreLayout _layout(ScoreMarks marks) => _layoutFor(_opts, marks, _half);

  @override
  ScoreLayout _layoutFor(DisplayOptions opts, ScoreMarks marks, bool half) {
    final tall = _isTallPage(opts);
    final scroll = opts.reflow || opts.continuous;
    return ScoreLayout(
      fit: opts.fit,
      halfView: opts.halfTurns && !opts.twoUp && !scroll && !tall,
      half: half,
      alternate:
          opts.twoUp && GeneralSettings.shared.advance == PageAdvance.alternate,
      halfTurns: opts.halfTurns && (scroll || tall) && !opts.reflow,
      tallPage: tall,
      splitOf: marks.splitOf,
    );
  }

  void _changedDisplay() {
    setState(() {
      if (_twoUp) _page -= _page % 2;
      _half = false;
    });
    PrefsStore.save();
  }

  Widget _displayCard() => Positioned.fill(
    child: DisplayOptionsCard(
      options: DisplayOptions.shared,
      runsOn: _scrollMode || _tallPage,
      onChanged: _changedDisplay,
      onClose: () => setState(() => _display = false),
      score: (id: _current.id, title: _current.title),
    ),
  );
}
