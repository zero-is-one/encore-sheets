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

  /// A score just opened: converts ink and marks saved the old way to its
  /// pages ([toPageSpace], which measures them), then shows them, and lays
  /// the pages out again at their measured shapes.
  Future<void> _openedDocument(PdfDocument document) async {
    await toPageSpace(document, _ink, _marks);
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

  void _showBack(int from) {
    _backTimer?.cancel();
    setState(() => _backTo = from);
    _backTimer = Timer(
      const Duration(seconds: 5),
      () => setState(() => _backTo = null),
    );
  }

  void _flashMark(Object mark) =>
      setState(() => _flash = (mark: mark, tick: _flash.tick + 1));
}
