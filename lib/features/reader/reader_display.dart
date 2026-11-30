part of 'reader_screen.dart';

/// Display options for [ReaderScreen] ([DisplayOptions]: half-page turns,
/// two pages in landscape, fit, scrolling, paper, brightness, performance
/// mode) and their card, opened by double-tapping the page or from the
/// Tools menu. With "Remember for this score" they come back next time.
mixin _DisplayOptions on State<ReaderScreen>, _PageTurns {
  late final DisplayOptions _opts =
      DisplayOptions.remembered[widget.score.id]?.copy() ?? DisplayOptions();

  /// The display options card is open.
  bool _display = false;

  set _settings(bool open);

  bool get _landscape;
  void _toggleScroll();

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

  void _changedDisplay() => setState(() {
    if (_twoUp) _page -= _page % 2;
    if (_opts.remember) {
      DisplayOptions.remembered[widget.score.id] = _opts.copy();
    } else {
      DisplayOptions.remembered.remove(widget.score.id);
    }
  });

  Widget _displayCard() => Positioned.fill(
    child: DisplayOptionsCard(
      title: widget.score.title,
      options: _opts,
      prefs: _prefs,
      onChanged: _changedDisplay,
      onAutoscroll: _toggleScroll,
      onEditZones: _editZones,
      onClose: () => setState(() => _display = false),
      onSettings: () => setState(() {
        _display = false;
        _settings = true;
      }),
    ),
  );
}
