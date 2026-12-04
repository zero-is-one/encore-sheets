part of 'reader_screen.dart';

/// What's drawn on the pages of [ReaderScreen] and the on-page editors:
/// jump links (tap to jump, then a "Back" pill for a few seconds), on-page
/// buttons and their editor, half-page split lines, pasted music, the
/// crop handles, and the annotation canvas while marking up.
mixin _PageMarks on State<ReaderScreen>, _PageTurns, _DisplayOptions {
  /// The current piece's marks and ink (they change as a setlist moves on).
  @override
  late ScoreMarks _marks = ScoreMarks.of(_current.id);
  late ScoreInk _ink = ScoreInk.of(_current.id);
  late final _annotation = AnnotationSession()..ink = _ink;

  /// The on-page buttons editor is open; [_placing] waits for a tap.
  bool _editButtons = false;
  bool _placing = false;
  PageButton? _selectedButton;

  /// Crop mode: handles over the current page.
  CropDraft? _crop;

  @override
  bool get _editingCrop => _crop != null;

  /// A score just opened: converts ink and marks saved the old way to its
  /// pages ([toPageSpace], which measures them), then shows them, and lays
  /// the pages out again at their measured shapes.
  Future<void> _openedDocument(PdfDocument document) async {
    await toPageSpace(document, _ink, _marks);
    if (mounted) setState(() {});
  }

  /// Find in score is open, and the match last stepped to.
  bool _finding = false;
  FindHit? _hit;

  /// The PDF's printed text, read the first time Find opens.
  ScoreTextIndex? _text;
  bool _textRead = false;

  /// After a jump: the page to go back to, while the Back pill shows.
  int? _backTo;
  Timer? _backTimer;

  bool get _annotating;
  PracticeTools get _practice;

  /// The page zooms for how the reader is held now (the window's shape on
  /// a desktop).
  Map<int, PageZoom> get _zoomsHere {
    final size = MediaQuery.sizeOf(context);
    return _marks.zoomsFor(landscape: size.width > size.height);
  }

  /// A page was zoomed (or back at the fit: [zoom] null): it shows that
  /// way each time it comes round.
  void _pageZoomed(int page, PageZoom? zoom) {
    final zooms = _zoomsHere;
    if (zoom == null) {
      if (zooms.remove(page) == null) return;
    } else {
      zooms[page] = zoom;
    }
    _marks.changed();
  }

  void _disposeMarks() {
    _backTimer?.cancel();
    _annotation.dispose();
    _crop?.dispose();
  }

  void _jump(JumpLink l) => _jumpTo(l.to);

  /// Goes to [page] (0-based), with a Back pill for a few seconds.
  void _jumpTo(int page) {
    final from = _page;
    _goTo(page);
    _backTimer?.cancel();
    setState(() => _backTo = from);
    _backTimer = Timer(
      const Duration(seconds: 5),
      () => setState(() => _backTo = null),
    );
  }

  void _runButton(PageButton b) {
    final m = _practice.metronome;
    switch (b.action) {
      case ButtonAction.tempo:
        m.setBpm(int.tryParse(b.value) ?? m.bpm);
        if (!m.running) m.toggle();
        _showToast(context.l10n.readerMetronomeBpm(m.bpm));
      case ButtonAction.metronome:
        m.toggle();
      case ButtonAction.audio:
        _practice.toggleTrack();
      case ButtonAction.nextPiece:
        _turnPastEnd(1);
      case ButtonAction.previousPiece:
        _turnPastEnd(-1);
      case ButtonAction.page:
        _goTo(((int.tryParse(b.value) ?? 1) - 1).clamp(0, 999));
      case ButtonAction.pitch:
        // The value names the note: "A4", "F♯3" (A4 when it's blank).
        final note = b.value.trim().replaceAll('#', '♯');
        _practice.playNote(note.isEmpty ? 'A4' : note);
      case ButtonAction.website:
        final v = b.value.trim();
        final uri = Uri.tryParse(v.contains('://') ? v : 'https://$v');
        if (v.isEmpty || uri == null) {
          return _showToast(context.l10n.readerNoWebAddress);
        }
        _openUrl(uri);
    }
  }

  void _openUrl(Uri uri) =>
      unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));

  void _placeButton(int page, Offset at) {
    final b = PageButton(
      page: page,
      at: at,
      label: context.l10n.readerButtonDefaultLabel,
      action: ButtonAction.metronome,
    );
    _marks.buttons.add(b);
    _marks.changed();
    setState(() {
      _placing = false;
      _selectedButton = b;
    });
  }

  /// Everything drawn over page [i] (0-based).
  Widget _pageOverlay(int i, PdfDocument document) {
    // Saved the old way: shown once converted to the page ([toPageSpace]).
    if (_marks.sheetSpace || _ink.sheetSpace) return const SizedBox.expand();
    final current = i == _page || (_twoUp && i == _page + 1);
    return Stack(
      fit: StackFit.expand,
      children: [
        PastedMusicLayer(
          marks: _marks,
          document: document,
          page: i,
          paper: _opts.paper.color,
        ),
        // Presenting a clean page by mirroring: the music only. (A second
        // screen shows its own clean page; this one keeps the markings.)
        if (!Presenter.shared.hidesMarkings)
          InkLayer(
            ink: _ink,
            page: i,
            session: _annotating ? _annotation : null,
          ),
        // The PDF's own links; not while marking up, editing or cropping.
        if (!_annotating && !_editButtons && _crop == null)
          PdfLinksLayer(
            document: document,
            page: i,
            onPage: (p) {
              if (p >= 0 && p < document.pages.length) _jumpTo(p);
            },
            onUrl: _openUrl,
          ),
        if (_editButtons)
          IgnorePointer(
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.25)),
          ),
        PageMarksLayer(
          marks: _marks,
          page: i,
          // The split line, where turns stop: not half-way through a turn.
          halfPage:
              (_halfView && !_half || _layout(_marks).halfTurns) &&
              !_annotating,
          onJump: _jump,
          onButton: _runButton,
          editButtons: _editButtons,
          selectedButton: _selectedButton,
          onEditButton: (b) => setState(() => _selectedButton = b),
        ),
        if (_editButtons && _placing)
          LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _placeButton(
                i,
                Offset(
                  d.localPosition.dx / box.maxWidth,
                  d.localPosition.dy / box.maxHeight,
                ),
              ),
            ),
          ),
        if (_crop case final c? when current) CropHandles(draft: c),
        if (_hit case final h? when h.page == i) FindOutline(hit: h),
        if (_annotating)
          AnnotationCanvas(
            session: _annotation,
            ink: _ink,
            marks: _marks,
            page: i,
            onMessage: _showToast,
          ),
      ],
    );
  }
}
