part of 'reader_screen.dart';

/// The full-screen cards over [ReaderScreen]: reader settings, app
/// settings, the score's Metadata, Support and the Tools cards (share,
/// backup, sync, ensemble, trash). At most one is open.
mixin _ReaderCards on State<ReaderScreen>, _PageTurns {
  /// Reader settings (controls and gestures).
  bool _settings = false;

  /// App settings (Settings in the Tools menu).
  bool _appSettings = false;

  /// Score details (the info button in the title dropdowns).
  bool _details = false;

  /// Support (Support in the Tools menu).
  bool _support = false;

  /// A card from the Tools menu (share, backup, sync, ensemble).
  ToolCard? _toolCard;

  /// The setlist [ToolCard.shareSetlist] shares.
  Setlist? _sharing;

  /// Gesture guide: shown on the first open, and from Reader settings.
  bool _guide = !ReaderOnboarding.gestureGuideSeen;

  ScoreMarks get _marks;

  /// A card is open (page taps and page-turn keys are off).
  bool get _cardOpen =>
      _settings ||
      _appSettings ||
      _details ||
      _support ||
      _guide ||
      _toolCard != null;

  void _closeCards() {
    _settings = false;
    _appSettings = false;
    _details = false;
    _support = false;
    _toolCard = null;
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
          onShowGuide: () => setState(() {
            _appSettings = false;
            _guide = true;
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
    if (_toolCard case final card?) Positioned.fill(child: _toolCardFor(card)),
    if (_guide)
      Positioned.fill(
        child: GestureGuide(
          prefs: _prefs,
          onClose: () => setState(_closeGuide),
        ),
      ),
  ];

  Widget _toolCardFor(ToolCard card) {
    void close() => setState(() => _toolCard = null);
    return switch (card) {
      ToolCard.shareScore => ShareCard.score(
        score: widget.score,
        onClose: close,
        onToast: _showToast,
      ),
      ToolCard.shareSetlist => ShareCard.setlist(
        setlist: _sharing ?? widget.setlist ?? sampleSetlists.first,
        onClose: close,
        onToast: _showToast,
      ),
      ToolCard.backup => BackupCard(onClose: close, onToast: _showToast),
      ToolCard.sync => SyncCard(onClose: close, onToast: _showToast),
      ToolCard.ensemble => EnsembleCard(onClose: close, onToast: _showToast),
      ToolCard.trash => TrashCard(onClose: close, onToast: _showToast),
      ToolCard.zones => ReflowZonesCard(
        marks: _marks,
        page: _page,
        onClose: close,
      ),
      ToolCard.present => PresentCard(onClose: close, onToast: _showToast),
    };
  }
}

/// Cards opened from the Tools menu.
enum ToolCard {
  shareScore,
  shareSetlist,
  backup,
  sync,
  ensemble,
  trash,
  present,
  zones,
}
