part of 'reader_screen.dart';

/// Tools a [Restriction] locks. Tapping one asks for the passcode, which
/// opens that tool alone. It locks again as soon as the reader no longer
/// shows it ([_shows]), however it closed, and shuts by itself once the
/// app has been in the background.
mixin _ToolLocks on State<ReaderScreen>, _InFront {
  /// Whether [t] is open here now.
  bool _shows(LockedTool t);

  /// Shuts [t], keeping what was done in it.
  void _shut(LockedTool t);

  /// A tool is on its way open: it isn't showing yet.
  bool _opening = false;

  /// Runs [open], which opens [t], asking for the passcode first when it's
  /// locked.
  Future<void> _openTool(LockedTool t, VoidCallback open) async {
    final r = Restrictions.shared;
    if (!r.locksTool(t)) return open();
    // Something may open another score meanwhile (MIDI, an Ensemble leader).
    if (!await askPasscode(context, t) || !mounted) return;
    _opening = true;
    try {
      r.open(t);
      open();
    } finally {
      _opening = false;
      _relock();
    }
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _relock();
  }

  /// Locks again what has closed. Called on every change of what shows.
  void _relock() {
    if (_opening) return;
    final r = Restrictions.shared;
    for (final t in r.opened) {
      if (!_shows(t)) r.close(t);
    }
  }

  /// Something locked while it shows: the app was in the background. It
  /// shuts on the next frame, so once the app is back in front: dialogs
  /// over the reader can't go before that.
  void _locksChanged() {
    if (_toShut.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _toShut.forEach(_shut);
    });
  }

  List<LockedTool> get _toShut => [
    for (final t in LockedTool.values)
      // MIDI setup is part of Settings and score details: it locks there.
      if (t != LockedTool.midi && Restrictions.shared.locksTool(t) && _shows(t))
        t,
  ];

  /// Closes what a tool opened over the reader (the cloud browser, a
  /// question).
  void _closeOver() {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive || _inFront) return;
    Navigator.of(context).popUntil((r) => identical(r, route));
  }

  @override
  void initState() {
    super.initState();
    Restrictions.shared.addListener(_locksChanged);
    // What opened this reader (the welcome screen's Import) is done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _relock();
    });
  }

  @override
  void dispose() {
    final r = Restrictions.shared..removeListener(_locksChanged);
    // The score closed. Not now: the widget tree can't take the change yet.
    final open = r.opened.where(_shows).toList();
    if (open.isNotEmpty) scheduleMicrotask(() => open.forEach(r.close));
    super.dispose();
  }
}

/// Which of the reader's screens and modes each [LockedTool] is.
extension _LockedTools on _ReaderScreenState {
  bool _showsTool(LockedTool t) => switch (t) {
    LockedTool.annotate => _annotating,
    LockedTool.crop => _crop != null,
    LockedTool.rearrange => _rearranging,
    LockedTool.actionButtons => _editor != null,
    LockedTool.share =>
      _toolCard == ToolCard.shareScore || _toolCard == ToolCard.shareSetlist,
    LockedTool.import => _pop == ReaderPop.import,
    LockedTool.present => _toolCard == ToolCard.present,
    LockedTool.ensemble => _toolCard == ToolCard.ensemble,
    LockedTool.sync => _toolCard == ToolCard.sync,
    LockedTool.ai => _toolCard == ToolCard.ai,
    LockedTool.midi => _appSettings || _details != null,
  };

  void _shutTool(LockedTool t) {
    // The page editor saves and leaves by itself.
    if (t == LockedTool.rearrange) return;
    _closeOver();
    switch (t) {
      case LockedTool.annotate:
        _annotation.finishText();
        _update(() => _annotating = _byStylus = false);
      case LockedTool.crop:
        final c = _crop!;
        _saveCropEdits(c);
        _update(() => _crop = null);
        // Its bar and handles listen to it until the next build.
        WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
      case LockedTool.actionButtons:
        _update(_closeEditor);
      case LockedTool.import:
        _closePop();
      case LockedTool.share ||
          LockedTool.present ||
          LockedTool.ensemble ||
          LockedTool.sync ||
          LockedTool.ai:
        _update(() => _toolCard = null);
      case LockedTool.rearrange || LockedTool.midi:
        break;
    }
  }

  /// Opens [pop], or closes it if it's open. Import may be locked.
  void _pickPop(ReaderPop pop) => pop == ReaderPop.import && _pop != pop
      ? unawaited(_openTool(LockedTool.import, () => _togglePop(pop)))
      : _togglePop(pop);

  /// The Share card on [l].
  void _shareSetlist(Setlist l) => unawaited(
    _openTool(
      LockedTool.share,
      () => _update(() {
        _pop = null;
        _sharing = l;
        _toolCard = ToolCard.shareSetlist;
      }),
    ),
  );
}
