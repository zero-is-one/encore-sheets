part of 'reader_screen.dart';

/// The state behind what's drawn on the pages of [ReaderScreen]: the
/// current piece's marks and ink, the Buttons editor's editor, where
/// a performance is in the score's links, crop and Find, and the Back pill
/// after a jump. What's drawn, and what jumps and buttons do, is in
/// `reader_action_buttons.dart`.
mixin _PageMarks on State<ReaderScreen>, _PageTurns, _DisplayOptions {
  /// The current piece's marks and ink (they change as a setlist moves on).
  @override
  late ScoreMarks _marks = ScoreMarks.of(_current.id);
  late ScoreInk _ink = ScoreInk.of(_current.id);
  late final _annotation = AnnotationSession()..ink = _ink;

  /// The Buttons editor is open (Tools › Buttons).
  ActionButtonsEditor? _editor;

  /// Where "next link" stands in this piece's links (pedals and keys).
  final _linkRun = LinkRun();

  /// The mark flashing for a moment: a link's landing after a jump, or a
  /// button a pedal ran.
  MarkFlash _flash = (mark: null, tick: 0);

  /// The button whose note is open, and where the button is in the page
  /// view (null when it isn't on screen). Closed by the next page turn.
  ({PageButton button, Rect? at})? _note;

  /// The button counting down before it acts.
  final _waiting = ButtonCountdown();

  /// The message its countdown started with.
  String? _waitToast;

  /// The button "next button" last ran (an index into this page's).
  int _buttonCursor = -1;

  /// Crop mode: a box for each page worked on, and the page whose handles
  /// show (in Two pages, either page of the spread).
  CropDraft? _crop;

  @override
  bool get _cropping => _crop != null;

  /// The current page shows whole, under the crop handles.
  @override
  bool get _editingCrop => _crop?.page == _page;

  /// Page [i]'s crop as it shows: none under the crop handles, the box
  /// being edited on the other page of the spread, else its saved crop.
  ({Rect? rect, double angle}) _shownCrop(int i) {
    final c = _crop;
    if (c != null && i == c.page) return (rect: null, angle: c.angle);
    if (c != null && c.changed.contains(i)) {
      final b = c.boxes[i]!;
      return (rect: b.rect == _wholePage ? null : b.rect, angle: b.angle);
    }
    return (rect: _marks.crops[i], angle: _marks.angles[i] ?? 0);
  }

  static const _wholePage = Rect.fromLTRB(0, 0, 1, 1);

  /// The pages crop can work on: the current page, and in Two pages the
  /// other page of the spread.
  List<int> _cropPages(int count) => [
    _page,
    if (_twoUp && _page + 1 < count) _page + 1,
  ];

  /// Makes page [p] the one being cropped. The spread lays out again, as
  /// it shows whole and the page it leaves shows cropped.
  void _selectCropPage(int p) => setState(() => _crop?.select(p));

  /// Cropping goes on with the page turned to, when the one worked on no
  /// longer shows.
  void _cropFollows() {
    final c = _crop;
    if (c != null && !_cropPages(_pageCount).contains(c.page)) c.select(_page);
  }

  int _measurementRevision = 0;

  /// The pages were edited or replaced: printed music chosen or copied is
  /// a place on a page that may be another now. One cut is put back.
  void _dropCopied() {
    if (!mounted) return;
    if (_annotation.selection == null && _annotation.copied == null) return;
    _annotation
      ..takeBackCut()
      ..update(() => _annotation.selection = _annotation.copied = null);
  }

  /// A score just opened: measures its pages ([givePageShapes]), then lays
  /// them out again at their measured shapes.
  Future<void> _openedDocument(PdfDocument document) async {
    final measured = pagesMeasured(document);
    await givePageShapes(document, _ink);
    if (measured || !mounted || !identical(document, _shownDocument)) return;
    _measurementRevision++;
    setState(() {});
  }

  /// Find in score is open, and the match last stepped to.
  bool _finding = false;
  FindHit? _hit;

  final _indices = <(int, DocumentVersion), ScoreTextIndex>{};
  int _searchGeneration = 0;
  bool _entire = true;
  String _query = '';
  Object? _indexing;

  void _closeFind() {
    _searchGeneration++;
    _indexing = null;
    _finding = false;
    _hit = null;
    _query = '';
    _entire = true;
  }

  /// After a jump: the page to go back to, while the Back pill shows.
  int? _backTo;
  Timer? _backTimer;

  /// After a jump into another piece of the setlist: the piece [_backTo]
  /// is in. Null for a jump within this piece.
  int? _backPiece;

  /// The Back pill is there for an undo (or redo) that went to this page:
  /// more of them keep the page it points at ([_UndoFollow]).
  int? _undoLanded;

  /// What that undo changed, outlined for a moment.
  InkChange? _undone;
  Timer? _undoneTimer;

  /// The page zooms for how the reader is held now (the window's shape on
  /// a desktop).
  Map<int, PageZoom> get _zoomsHere {
    final size = MediaQuery.sizeOf(context);
    return _marks.zoomsFor(landscape: size.width > size.height);
  }

  /// A page was zoomed (or back at the fit: [zoom] null): it shows that
  /// way each time it comes round. Saved without notifying: the page shows
  /// it already, so a pinch ending doesn't build the whole reader again.
  void _pageZoomed(int page, PageZoom? zoom) {
    final zooms = _zoomsHere;
    if (zoom == null) {
      if (zooms.remove(page) == null) return;
    } else {
      zooms[page] = zoom;
    }
    _marks.zoomed();
  }

  /// Reflow's zones, every page's systems end to end, kept until the marks
  /// or the score change: worked out again on every build, Reflow would
  /// see a new list each time.
  ({Object key, List<({int page, Rect rect})> zones})? _reflowZonesCache;

  List<({int page, Rect rect})> _reflowZones(PdfDocument document, int count) {
    final key = (document, count, _marks, _marks.revision);
    if (_reflowZonesCache case final c? when c.key == key) return c.zones;
    final zones = [
      for (var p = 0; p < count; p++)
        if (!_marks.zonesPending(p))
          for (final r in _marks.shownZonesOf(p)) (page: p, rect: r),
    ];
    _reflowZonesCache = (key: key, zones: zones);
    return zones;
  }

  /// Reflow is still finding systems on pages after its last zone: its
  /// strip ends in a Reading gap and waits there.
  bool _reflowMore(PdfDocument document, int count) {
    final zones = _reflowZones(document, count);
    return _marks.zonesPendingAfter(zones.isEmpty ? -1 : zones.last.page);
  }

  void _disposeMarks() {
    _waiting.dispose();
    _backTimer?.cancel();
    _undoneTimer?.cancel();
    _annotation.dispose();
    _editor?.dispose();
    _crop?.dispose();
  }

  /// Closes the Buttons editor.
  void _closeEditor() {
    _editor?.dispose();
    _editor = null;
  }

  /// Goes to [page] (0-based), with a Back pill for a few seconds.
  void _jumpTo(int page) {
    final from = _page;
    _goTo(page);
    _showBack(from);
  }

  /// The Back pill, to page [from] of this piece, or of setlist piece
  /// [piece] when the jump left it.
  void _showBack(int from, {int? piece}) {
    setState(() {
      _backTo = from;
      _backPiece = piece;
      _undoLanded = null;
    });
    _hideBackLater();
  }

  /// A finger is on the seek bar: the controls don't hide under it.
  bool _scrubbing = false;

  void _hideBackLater() {
    _backTimer?.cancel();
    _backTimer = Timer(const Duration(seconds: 5), () {
      // The seek bar may grow when the pill goes: not under a finger.
      if (_scrubbing) return _hideBackLater();
      setState(() {
        _backTo = null;
        _backPiece = null;
      });
    });
  }

  void _flashMark(Object mark) =>
      setState(() => _flash = (mark: mark, tick: _flash.tick + 1));
}
