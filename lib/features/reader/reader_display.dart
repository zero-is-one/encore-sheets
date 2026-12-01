part of 'reader_screen.dart';

/// Display options for [ReaderScreen] ([DisplayOptions]: half-page turns,
/// two pages in landscape, fit, scrolling, paper, reflow) and their card, opened by double-tapping the page or from the
/// Tools menu. With "Remember for this score" they come back next time.
mixin _DisplayOptions on State<ReaderScreen>, _PageTurns {
  @override
  late final DisplayOptions _opts =
      DisplayOptions.remembered[widget.score.id]?.copy() ?? _defaultDisplay();

  /// A score with nothing remembered: Page advance › Half page reads it in
  /// half-page turns.
  static DisplayOptions _defaultDisplay() {
    final d = DisplayOptions();
    if (GeneralSettings.shared.advance == PageAdvance.half) {
      d.view = ViewMode.halfPage;
    }
    return d;
  }

  /// The display options card is open.
  bool _display = false;

  bool get _landscape;

  /// Opens the reflow zone editor.
  void _editZones();

  /// Pages scroll vertically: Continuous, or a single page fitted to the
  /// width (Width, or Best in landscape).
  bool get _scrollMode =>
      _opts.reflow ||
      !_twoUp &&
          (_opts.continuous ||
              _opts.fit == FitMode.width ||
              (_opts.fit == FitMode.best && _landscape));

  void _changedDisplay() {
    setState(() {
      if (_twoUp) _page -= _page % 2;
      if (_opts.remember) {
        DisplayOptions.remembered[widget.score.id] = _opts.copy();
      } else {
        DisplayOptions.remembered.remove(widget.score.id);
      }
    });
    PrefsStore.save();
  }

  Widget _displayCard() => Positioned.fill(
    child: DisplayOptionsCard(
      title: widget.score.title,
      options: _opts,
      onChanged: _changedDisplay,
      onEditZones: _editZones,
      onClose: () => setState(() => _display = false),
    ),
  );
}
