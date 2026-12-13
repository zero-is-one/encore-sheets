part of 'reader_screen.dart';

/// The state behind what's drawn on the pages of [ReaderScreen]: the
/// current piece's marks and ink, the Links & Buttons panel's editor, where
/// a performance is in the score's links, crop and Find, and the Back pill
/// after a jump. What's drawn, and what jumps and buttons do, is in
/// `reader_action_buttons.dart`.
mixin _PageMarks on State<ReaderScreen>, _PageTurns, _DisplayOptions {
  /// The current piece's marks and ink (they change as a setlist moves on).
  @override
  late ScoreMarks _marks = ScoreMarks.of(_current.id);
  late ScoreInk _ink = ScoreInk.of(_current.id);
  late final _annotation = AnnotationSession()..ink = _ink;

  /// The Links & Buttons panel is open (Tools › Links & Buttons).
  ActionButtonsEditor? _editor;

  /// Where "next link" stands in this piece's links (pedals and keys).
  final _linkRun = LinkRun();

  /// The mark flashing for a moment: a link's landing after a jump, or a
  /// button a pedal ran.
  MarkFlash _flash = (mark: null, tick: 0);

  /// The button "next button" last ran (an index into this page's).
  int _buttonCursor = -1;

  /// Crop mode: handles over the current page.
  CropDraft? _crop;

  @override
  bool get _editingCrop => _crop != null;

  int _measurementRevision = 0;

  /// A score just opened: measures its pages ([givePageShapes]), then lays
  /// them out again at their measured shapes.
  Future<void> _openedDocument(PdfDocument document) async {
    await givePageShapes(document, _ink);
    _measurementRevision++;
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

  /// After a jump into another piece of the setlist: the piece [_backTo]
  /// is in. Null for a jump within this piece.
  int? _backPiece;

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
        for (final r in _marks.zonesOf(p)) (page: p, rect: r),
    ];
    _reflowZonesCache = (key: key, zones: zones);
    return zones;
  }

  void _disposeMarks() {
    _backTimer?.cancel();
    _annotation.dispose();
    _editor?.dispose();
    _crop?.dispose();
  }

  /// Closes the Links & Buttons panel.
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
    _backTimer?.cancel();
    setState(() {
      _backTo = from;
      _backPiece = piece;
    });
    _backTimer = Timer(
      const Duration(seconds: 5),
      () => setState(() {
        _backTo = null;
        _backPiece = null;
      }),
    );
  }

  void _flashMark(Object mark) =>
      setState(() => _flash = (mark: mark, tick: _flash.tick + 1));
}
