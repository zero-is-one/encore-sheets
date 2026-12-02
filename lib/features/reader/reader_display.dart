part of 'reader_screen.dart';

/// Display options for [ReaderScreen] ([DisplayOptions]: the view, fit,
/// turn by, paper) and their card, opened by double-tapping the page or
/// from the Tools menu. The defaults ([DisplayOptions.shared]) serve every
/// score that doesn't override them ([ScoreDisplays]): a change on the
/// card shows at once and is saved.
mixin _DisplayOptions on State<ReaderScreen>, _PageTurns {
  @override
  DisplayOptions get _opts => ScoreDisplays.of(widget.score.id);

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
  bool get _tallPage {
    if (_twoUp || _scrollMode || _opts.fit != FitMode.width) return false;
    final size = MediaQuery.sizeOf(context);
    return size.width / size.height > ScorePage.aspectRatio;
  }

  /// The score view's fit, half-page and alternate turns.
  ScoreLayout _layout(ScoreMarks marks) => ScoreLayout(
    fit: _opts.fit,
    halfView: _halfView,
    half: _half,
    alternate: _alternate,
    halfTurns: _opts.halfTurns && (_scrollMode || _tallPage) && !_opts.reflow,
    tallPage: _tallPage,
    splitOf: marks.splitOf,
  );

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
      score: (id: widget.score.id, title: widget.score.title),
    ),
  );
}
