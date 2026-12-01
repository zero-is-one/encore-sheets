part of 'reader_screen.dart';

/// Display options for [ReaderScreen] ([DisplayOptions]: the view, fit,
/// half-page turns, paper, reflow) and their card, opened by
/// double-tapping the page or from the Tools menu. With "Remember for this
/// score" they're kept for the score; without, the card's changes become
/// the default ([DisplayOptions.defaults]) for every score that has none
/// of its own. "Apply to" copies them to the setlist or to every score.
mixin _DisplayOptions on State<ReaderScreen>, _PageTurns {
  @override
  late final DisplayOptions _opts =
      DisplayOptions.remembered[widget.score.id]?.copy() ?? _defaultDisplay();

  /// A score with nothing remembered: the default options, and with Page
  /// advance › Half page, half-page turns.
  static DisplayOptions _defaultDisplay() {
    final d = DisplayOptions.defaults.copy()..remember = false;
    if (GeneralSettings.shared.advance == PageAdvance.half &&
        d.view == ViewMode.pages) {
      d.view = ViewMode.halfPage;
    }
    return d;
  }

  /// The display options card is open.
  bool _display = false;

  bool get _landscape;

  /// Opens the reflow zone editor.
  void _editZones();

  @override
  bool get _halfView => _opts.halfPage && !_twoUp;

  /// Pages scroll vertically: Continuous, or a single page fitted to the
  /// width (Width, or Best in landscape).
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
      if (_opts.remember) {
        DisplayOptions.remembered[widget.score.id] = _opts.copy();
      } else {
        DisplayOptions.remembered.remove(widget.score.id);
        DisplayOptions.defaults = _opts.copy()..remember = false;
      }
    });
    PrefsStore.save();
  }

  /// Every score in the setlist keeps these options as its own.
  void _applyToSetlist() {
    for (final s in _pieces?.scores ?? const <Score>[]) {
      DisplayOptions.remembered[s.id] = _opts.copy()..remember = true;
    }
    setState(() => _opts.remember = true);
    PrefsStore.save();
    _showToast(context.l10n.displayAppliedSetlist);
  }

  /// These options become the default, and no score keeps its own.
  void _applyToAll() {
    DisplayOptions.remembered.clear();
    DisplayOptions.defaults = _opts.copy()..remember = false;
    setState(() => _opts.remember = false);
    PrefsStore.save();
    _showToast(context.l10n.displayAppliedAll);
  }

  Widget _displayCard() => Positioned.fill(
    child: DisplayOptionsCard(
      title: widget.score.title,
      options: _opts,
      onChanged: _changedDisplay,
      onEditZones: _editZones,
      onApplyAll: _applyToAll,
      onApplySetlist: _pieces == null ? null : _applyToSetlist,
      onClose: () => setState(() => _display = false),
    ),
  );
}
