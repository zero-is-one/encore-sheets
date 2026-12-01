part of 'reader_screen.dart';

/// Display options for [ReaderScreen] ([DisplayOptions]: the view, fit,
/// turn by, paper) and their card, opened by double-tapping the page or
/// from the Tools menu. One set serves every score
/// ([DisplayOptions.shared]): a change on the card shows at once and is
/// saved for all of them.
mixin _DisplayOptions on State<ReaderScreen>, _PageTurns {
  @override
  DisplayOptions get _opts => DisplayOptions.shared;

  /// Performance mode and auto-advance, for this reader only.
  final _session = ReaderSession();

  /// The display options card is open.
  bool _display = false;

  bool get _landscape;

  /// Opens the reflow zone editor.
  void _editZones();

  /// Turn by half page on a single page that fits the screen: the next
  /// page's top shows over this page's bottom first.
  @override
  bool get _halfView => _opts.halfTurns && !_twoUp && !_scrollMode;

  /// Pages scroll vertically: Continuous, or a single page fitted to the
  /// width (Width, or Auto in landscape).
  bool get _scrollMode =>
      _opts.reflow ||
      !_twoUp &&
          (_opts.continuous ||
              _opts.fit == FitMode.width ||
              (_opts.fit == FitMode.best && _landscape));

  /// The score view's fit, half-page and alternate turns.
  ScoreLayout _layout(ScoreMarks marks) => ScoreLayout(
    fit: _opts.fit,
    halfView: _halfView,
    half: _half,
    alternate: _alternate,
    halfTurns: _opts.halfTurns && _scrollMode && !_opts.reflow,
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
      options: _opts,
      twoUp: _twoUp,
      scrollMode: _scrollMode,
      onChanged: _changedDisplay,
      onEditZones: _editZones,
      onClose: () => setState(() => _display = false),
    ),
  );
}
