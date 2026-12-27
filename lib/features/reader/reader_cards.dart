part of 'reader_screen.dart';

/// The full-screen cards over [ReaderScreen]: app settings, the score's
/// Metadata, the page grid and the Tools cards (share, backup,
/// sync, ensemble, trash). At most one is open.
mixin _ReaderCards on State<ReaderScreen>, _ToolLocks, _PageTurns {
  /// App settings (Settings in the Tools menu).
  bool _appSettings = false;

  /// The setting Settings opens at (picked in search); its first category
  /// when null.
  SettingEntry? _settingAt;

  /// The score whose details are open: the info button in the title
  /// dropdowns, or a Scores row's ⋯ › Edit metadata.
  Score? _details;

  /// The score being previewed: the eye over the Metadata cover, or a
  /// Scores row's ⋯ › Preview. Over the Metadata popup when opened from
  /// it, so closing goes back there.
  Score? _preview;

  /// The open score's pages showing now, for Print and Share: two in a
  /// spread, or half-way through a half-page turn. Scrolling shows bits of
  /// several, so there it's the page you're on.
  PageRange get _openPages => (
    from: _page,
    to: (_twoUp && !_opts.reflow && !_opts.continuous) || (_halfView && _half)
        ? math.min(_page + 1, math.max(_page, _pageCount - 1))
        : _page,
  );

  /// A card from the Tools menu (share, backup, sync, ensemble).
  ToolCard? _toolCard;

  /// The setlist [ToolCard.shareSetlist] shares.
  Setlist? _sharing;

  /// The controls were hidden until an action opened the popover showing
  /// (see [_ToolActions._openToolPop]).
  bool _popShowedControls = false;

  /// The page grid (the seek bar's grid button), over these pages.
  SeekPages? _grid;

  /// Gesture guide: shown once, the first time the app opens a score (in
  /// the main app: a score window couldn't save that it was seen).
  bool _guide = !ReaderOnboarding.gestureGuideSeen && !WindowMode.scoreWindow;

  /// Opens Settings at [e] (its category, and its page if it has one).
  void _openSettingAt(SettingEntry e) => setState(() {
    _appSettings = true;
    _settingAt = e;
  });

  /// Opens [score] in a new tab (on the reader's page, if it is the open
  /// score).
  void _openInTab(Score score);

  /// Opens [setlist] in the setlist editor.
  void _openSetlistEditor(Setlist setlist);

  /// What the File tab of [score]'s details opens.
  FileTabActions _fileActions(Score score);

  /// A card is open (page taps and page-turn keys are off).
  bool get _cardOpen =>
      _appSettings ||
      _details != null ||
      _preview != null ||
      _guide ||
      _toolCard != null ||
      _grid != null;

  void _closeCards() {
    _grid = null;
    _appSettings = false;
    _settingAt = null;
    _details = null;
    _preview = null;
    _toolCard = null;
    _closeGuide();
  }

  void _closeGuide() {
    _guide = false;
    ReaderOnboarding.gestureGuideSeen = true;
  }

  /// Height of the on-screen keyboard: the reader isn't resized for it
  /// (it goes over the music), so cards stop above it themselves.
  double get _keyboard => MediaQuery.viewInsetsOf(context).bottom;

  /// Score details or a Scores row's menu › New window: [score] in a window
  /// of its own, on [page] if given, else on the reader's page if it is the
  /// open score. The reader stays as it is.
  Future<void> _openInWindow(Score score, {int? page}) async {
    final failed = context.l10n.scoreWindowFailed;
    page ??= score.id == _score.id ? _page : null;
    final opened = await ScoreWindows.shared.open(score, page: page);
    if (!opened && mounted) _showToast(failed);
  }

  /// Stack children for the open card, if any. A score window has no
  /// settings or metadata: it doesn't edit.
  List<Widget> _cards(int pageCount) => [
    if (_appSettings && !WindowMode.scoreWindow)
      _card(
        AppSettingsCard(
          // A new card for each setting it opens at.
          key: ValueKey(_settingAt),
          open: _settingAt,
          onClose: () => setState(() {
            _appSettings = false;
            _settingAt = null;
          }),
          // Settings › Support › Touch gestures: the guide shown on first
          // open, again.
          onGestures: () => setState(() {
            _appSettings = false;
            _settingAt = null;
            _guide = true;
          }),
        ),
      ),
    if (_details case final score? when !WindowMode.scoreWindow)
      _card(
        ScoreDetailsCard(
          score: score,
          // The reader's page only means something for the open score.
          page: score.id == _score.id ? _page : null,
          pageCount: score.id == _score.id ? pageCount : null,
          onClose: () => setState(() => _details = null),
          onNewTab: () {
            setState(() => _details = null);
            _openInTab(score);
          },
          onNewWindow: ScoreWindows.shared.canOpen(score)
              ? () {
                  setState(() => _details = null);
                  unawaited(_openInWindow(score));
                }
              : null,
          onPreview: () => setState(() => _preview = score),
          fileActions: _fileActions(score),
          onEditSetlist: (l) {
            setState(() => _details = null);
            _openSetlistEditor(l);
          },
        ),
      ),
    if (_preview case final score?)
      _card(
        keyboard: false,
        ScorePreviewCard(
          key: ValueKey(score.id),
          score: score,
          paper: _opts.paper,
          // The open score starts on the reader's page.
          page: score.id == _score.id ? _page : 0,
          onClose: () => setState(() => _preview = null),
        ),
      ),
    if (_toolCard case final card?) _card(_toolCardFor(card)),
    if (_grid case final pages?)
      _card(
        PageGridCard(
          pages: pages,
          title: _setlist?.name ?? _score.title,
          paper: _opts.paper,
          onClose: () => setState(() => _grid = null),
        ),
      ),
    if (_guide)
      _card(GestureGuide(prefs: _prefs, onClose: () => setState(_closeGuide))),
  ];

  /// [child] filling the reader (above the keyboard, unless not
  /// [keyboard]), holding focus and screen readers while it is open.
  Widget _card(Widget child, {bool keyboard = true}) => Positioned.fill(
    bottom: keyboard ? _keyboard : null,
    child: CardScope(child: child),
  );

  Widget _toolCardFor(ToolCard card) {
    void close() => setState(() => _toolCard = null);
    return switch (card) {
      ToolCard.shareScore => ShareCard.score(
        score: _score,
        openPages: _openPages,
        inSetlist: _savedSetlist,
        onClose: close,
      ),
      ToolCard.shareSetlist => ShareCard.setlist(
        setlist: _sharing ?? _savedSetlist ?? Library.shared.setlists.first,
        onClose: close,
      ),
      ToolCard.print => ShareCard.print(
        score: _score,
        openPages: _openPages,
        inSetlist: _savedSetlist,
        onClose: close,
      ),
      ToolCard.backup => BackupCard(
        onClose: close,
        onToast: _showToast,
        onOpenMerge: () {
          SyncCard.showMerge();
          unawaited(
            _openTool(
              LockedTool.sync,
              () => setState(() => _toolCard = ToolCard.sync),
            ),
          );
        },
      ),
      ToolCard.sync => SyncCard(
        onClose: close,
        onToast: _showToast,
        // Sync points to restoring a backup.
        onOpenBackup: () {
          BackupCard.showRestore();
          setState(() => _toolCard = ToolCard.backup);
        },
      ),
      ToolCard.ensemble => EnsembleCard(
        score: _score,
        inSetlist: _setlist != null,
        onClose: close,
        onToast: _showToast,
      ),
      ToolCard.trash => TrashCard(
        onClose: close,
        onToast: _showToast,
        onOpen: _openMade,
      ),
      ToolCard.zones => ZoneEditor(
        score: _score,
        marks: _marks,
        page: _page,
        onClose: close,
      ),
      ToolCard.present => PresentCard(onClose: close, onToast: _showToast),
      ToolCard.ai => AiConnectionsCard(onClose: close),
      ToolCard.faceGestures => FaceGesturesPanel(onClose: close),
    };
  }
}

/// Cards opened from the Tools menu.
enum ToolCard {
  shareScore,
  shareSetlist,
  print,
  backup,
  sync,
  ensemble,
  trash,
  present,
  zones,
  ai,
  faceGestures,
}

/// What the File tab of the score details does in the reader.
extension _FileTab on _ReaderScreenState {
  /// Opens the page editor on [of]. An item has no PDF of its own:
  /// rearranges the book it's in.
  void _rearrange(Score of) {
    final score = Library.shared.parentOf(of) ?? of;
    if (score.isItem) return;
    if (Library.shared.isTrashed(score.id)) {
      return showInTrashToast(Overlay.of(context, rootOverlay: true), score);
    }
    _update(() => _rearranging = true);
    unawaited(
      PageEditorScreen.open(context, score: score).whenComplete(() {
        if (mounted) _update(() => _rearranging = false);
      }),
    );
  }

  /// What the File tab of [score]'s details opens. Crop works on the page
  /// in the reader, so only the open score has it.
  FileTabActions _fileTab(Score score) {
    final open = score.id == _current.id;
    return FileTabActions(
      onShare: () {
        if (!open) return unawaited(shareScoreFromList(context, score));
        _update(() => _details = null);
        _onTool(ReaderTool.share);
      },
      onRearrange: () =>
          unawaited(_openTool(LockedTool.rearrange, () => _rearrange(score))),
      onCrop: open
          ? () {
              _update(() => _details = null);
              _onTool(ReaderTool.crop);
            }
          : null,
      onOpenScore: _openMade,
      guard: (change) => unawaited(_openTool(LockedTool.rearrange, change)),
    );
  }
}
