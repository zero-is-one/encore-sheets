part of 'reader_screen.dart';

/// Display options for [ReaderScreen] ([DisplayOptions]: the view, fit,
/// turn by) and their card, opened by touching and holding the page or
/// from the Tools menu. They come from the display mode in use
/// ([DisplayModes]): Portrait or Landscape by the window's shape, Big
/// screen on a big window, a mode of the user's own when its When
/// matches, or the one pinned on the card. Every score reads the same.
mixin _DisplayOptions on State<ReaderScreen>, _PageTurns, _ReaderCards {
  @override
  DisplayOptions get _opts => DisplayModes.resolve(inSetlist: _setlist != null);

  /// The mode this reader last laid pages out for, and its options then.
  /// By uid: the modes are made again when another window sends them.
  String? _modeShown;
  final _modeOptions = DisplayOptions();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Turning the tablet or resizing the window can change the mode.
    MediaQuery.sizeOf(context);
    _modeMaybeChanged();
  }

  /// After the mode in use may have changed: two pages start on an even
  /// page, and a half-page turn starts over.
  void _modeMaybeChanged() {
    final opts = _opts;
    final mode = DisplayModes.inUse?.uid;
    if (_modeShown != null &&
        (mode != _modeShown || !sameModeParts(opts, _modeOptions))) {
      if (_twoUp) _page -= _page % 2;
      _alternateOffset = false;
      _half = false;
    } else if (_modeShown == null && _twoUp && _spreadTurns) {
      // Opened on the page it was left on, perhaps one at a time.
      _page -= _page % 2;
    }
    _modeShown = mode;
    copyModeParts(opts, _modeOptions);
  }

  /// Performance mode and auto-advance, for this reader only.
  @override
  final _session = ReaderSession();

  /// The display options card is open.
  bool _display = false;

  /// Turn by half page on a single page that fits the screen: the next
  /// page's top shows over this page's bottom first.
  @override
  bool get _halfView => _halvesWith(_opts, _currentAspect);

  /// Not with another device showing the facing page (Ensemble spread):
  /// turns go two pages at a time, and the next page's top is there.
  bool _halvesWith(DisplayOptions opts, double aspect) =>
      opts.halfTurns &&
      !_cropping &&
      !opts.twoUp &&
      !opts.reflow &&
      !opts.continuous &&
      !Ensemble.shared.leadsSpread &&
      !_isTallPage(opts, aspect);

  @override
  bool get _atSplits => _opts.turnBy == TurnBy.splits;

  /// Pages scroll vertically: the Scroll and Reflow views, and only those.
  /// Cropping shows whole pages whatever the view.
  bool get _scrollMode => !_cropping && (_opts.reflow || _opts.continuous);

  /// One page at a time drawn as wide as the screen and taller than it:
  /// Fit width on a screen wider than the page's shape (sideways). Turns
  /// step down it before going to the next page.
  bool get _tallPage => _isTallPage(_opts, _currentAspect);

  /// The open score's document, as last shown ([_Body._body]).
  PdfDocument? _shownDocument;

  /// The page showing's width over height as it shows (cropped; whole
  /// while its crop is being edited).
  double get _currentAspect =>
      _aspectOf(_shownDocument, _marks, _page, cropped: !_editingCrop);

  bool get _editingCrop;

  /// Crop is open.
  bool get _cropping;

  /// Page [page]'s width over height as it shows in [document].
  double _aspectOf(
    PdfDocument? document,
    ScoreMarks marks,
    int page, {
    bool cropped = true,
  }) => document == null
      ? letterAspect
      : shownAspect(
          pageAspect(document, page),
          cropped ? marks.crops[page] : null,
        );

  bool _isTallPage(DisplayOptions opts, double aspect) {
    if (_cropping ||
        opts.twoUp ||
        opts.reflow ||
        opts.continuous ||
        opts.fit != FitMode.width) {
      return false;
    }
    final size = MediaQuery.sizeOf(context);
    return size.height > 0 && size.width / size.height > aspect;
  }

  /// The score view's fit, half-page and alternate turns.
  ScoreLayout _layout(ScoreMarks marks) =>
      _layoutFor(_opts, marks, _half, aspect: _currentAspect);

  ScoreLayout _layoutFor(
    DisplayOptions opts,
    ScoreMarks marks,
    bool half, {
    required double aspect,
  }) {
    final tall = _isTallPage(opts, aspect);
    final scroll = opts.reflow || opts.continuous;
    return ScoreLayout(
      fit: opts.fit,
      halfView: _halvesWith(opts, aspect),
      half: half,
      alternate: opts.twoUp && opts.advance == PageAdvance.alternate,
      halfTurns: opts.halfTurns && (scroll || tall) && !opts.reflow,
      tallPage: tall,
      advance: opts.advance,
      scrollStep: opts.scrollStep,
      // Turn by Half page ignores the split lines: 50/50, every page.
      splitOf: opts.turnBy == TurnBy.splits ? marks.splitOf : null,
      stopsAt: opts.turnBy == TurnBy.splits ? marks.stopsAt : null,
    );
  }

  void _changedDisplay() {
    setState(() {
      if (_twoUp) _page -= _page % 2;
      _alternateOffset = false;
      _half = false;
    });
    _modeMaybeChanged();
    _saveDisplay();
  }

  void _saveDisplay() {
    PrefsStore.save();
    // A score window saves nothing: the main app saves it.
    DisplayModes.relay?.call();
  }

  /// Display modes changed outside this reader ([DisplayModes.changed]):
  /// in Settings, or in another window. They may not touch how the pages
  /// are laid out here (another mode's, auto-scroll's speed).
  void _displayReceived() {
    if (!mounted) return;
    setState(_modeMaybeChanged);
  }

  Widget _displayCard() => Positioned.fill(
    child: DisplayOptionsCard(
      options: _opts,
      inSetlist: _setlist != null,
      runsOn: _scrollMode || _tallPage,
      onChanged: _changedDisplay,
      onClose: () => setState(() => _display = false),
      // A score window has no settings.
      onEditModes: WindowMode.scoreWindow
          ? null
          : () {
              _display = false;
              _openSettingAt(SettingEntry.displayModes);
            },
    ),
  );
}
