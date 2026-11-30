part of 'reader_screen.dart';

/// Display options for [ReaderScreen] (half-page turns, two pages in
/// landscape, paper tone, brightness) and their card, opened by
/// double-tapping the page or from the Tools menu.
mixin _DisplayOptions on State<ReaderScreen>, _PageTurns {
  bool _twoUpPref = false;
  bool _halfPage = false;
  Paper _paper = Paper.white;
  double _brightness = 1;

  /// The display options card is open.
  bool _display = false;

  set _settings(bool open);

  Widget _displayCard() => Positioned.fill(
    child: DisplayOptionsCard(
      title: widget.score.title,
      halfPage: _halfPage,
      twoUp: _twoUpPref,
      paper: _paper,
      brightness: _brightness,
      onHalfPage: (v) => setState(() => _halfPage = v),
      onTwoUp: (v) => setState(() {
        _twoUpPref = v;
        if (v) _page -= _page % 2;
      }),
      onPaper: (p) => setState(() => _paper = p),
      onBrightness: (b) => setState(() => _brightness = b),
      onClose: () => setState(() => _display = false),
      onSettings: () => setState(() {
        _display = false;
        _settings = true;
      }),
    ),
  );
}
