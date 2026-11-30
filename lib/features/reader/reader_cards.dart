part of 'reader_screen.dart';

/// The full-screen cards over [ReaderScreen]: reader settings, app
/// settings, the score's Metadata and Support. At most one is open.
mixin _ReaderCards on State<ReaderScreen>, _PageTurns {
  /// Reader settings (controls and gestures).
  bool _settings = false;

  /// App settings (Settings in the Tools menu).
  bool _appSettings = false;

  /// Score details (the info button in the title dropdowns).
  bool _details = false;

  /// Support (Support in the Tools menu).
  bool _support = false;

  /// Gesture guide: shown on the first open, and from Reader settings.
  bool _guide = !ReaderOnboarding.gestureGuideSeen;

  /// A card is open (page taps and page-turn keys are off).
  bool get _cardOpen =>
      _settings || _appSettings || _details || _support || _guide;

  void _closeCards() {
    _settings = false;
    _appSettings = false;
    _details = false;
    _support = false;
    _closeGuide();
  }

  void _closeGuide() {
    _guide = false;
    ReaderOnboarding.gestureGuideSeen = true;
  }

  /// Stack children for the open card, if any.
  List<Widget> _cards(int pageCount) => [
    if (_settings)
      Positioned.fill(
        child: ReaderSettingsCard(
          prefs: _prefs,
          onChanged: () => setState(() {}),
          onClose: () => setState(() => _settings = false),
          onShowGuide: () => setState(() {
            _settings = false;
            _guide = true;
          }),
        ),
      ),
    if (_appSettings)
      Positioned.fill(
        child: AppSettingsCard(
          onClose: () => setState(() => _appSettings = false),
          onReaderSettings: () => setState(() {
            _appSettings = false;
            _settings = true;
          }),
        ),
      ),
    if (_details)
      Positioned.fill(
        child: ScoreDetailsCard(
          score: widget.score,
          page: _page,
          pageCount: pageCount,
          onClose: () => setState(() => _details = false),
        ),
      ),
    if (_support)
      Positioned.fill(
        child: SupportCard(onClose: () => setState(() => _support = false)),
      ),
    if (_guide)
      Positioned.fill(
        child: GestureGuide(
          prefs: _prefs,
          onClose: () => setState(_closeGuide),
        ),
      ),
  ];
}
