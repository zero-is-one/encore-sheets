import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';

/// Draws page [pageNumber] (1-based) of the stand-in photo source. Tests
/// inject one so they can skip PDF rendering.
typedef ScanPageBuilder = Widget Function(BuildContext context, int pageNumber);

/// US Letter, portrait: the shape of a stand-in page.
const scanPageAspect = 8.5 / 11;

/// Page corners as fractions of the photo, clockwise from top-left: what
/// edge detection "found" on a slightly skewed sheet.
const detectedCorners = [
  Offset(0.07, 0.05),
  Offset(0.94, 0.08),
  Offset(0.96, 0.95),
  Offset(0.05, 0.93),
];

/// The whole photo, for one no page was found in.
const wholePhotoCorners = [
  Offset(0, 0),
  Offset(1, 0),
  Offset(1, 1),
  Offset(0, 1),
];

/// One captured photo.
class ScanPage {
  ScanPage({
    required this.id,
    required this.sourcePage,
    this.aspect = scanPageAspect,
  }) : corners = List.of(detectedCorners);

  final int id;

  /// 1-based page of the stand-in source this photo shows.
  final int sourcePage;

  /// The upright photo's width over its height, before [quarterTurns].
  final double aspect;

  /// Clockwise quarter turns, 0–3.
  int quarterTurns = 0;

  /// Crop corners (see [detectedCorners]), dragged by the user.
  final List<Offset> corners;
}

/// A scanning session: captured pages, the one being reviewed and the
/// output settings. Photos come from the camera ([addPhoto]); without any
/// (tests) [capture] cycles through stand-in pages.
class ScanSession extends ChangeNotifier {
  ScanSession({required this.sourcePages, DateTime? now})
    : name = defaultScanName(now ?? DateTime.now());

  /// Pages the stand-in source has; captures cycle through them.
  final int sourcePages;

  final List<ScanPage> _pages = [];

  /// The photos taken, in the order taken (a page's [ScanPage.sourcePage]
  /// is its photo, 1-based).
  final List<Uint8List> photos = [];

  /// Pages are real photos (not stand-ins).
  bool get real => photos.isNotEmpty;

  /// Adds a photo as a new page with its page [corners] and its shape
  /// ([ScanPage.aspect]), and selects it.
  void addPhoto(Uint8List bytes, List<Offset> corners, double aspect) {
    photos.add(bytes);
    final p = ScanPage(
      id: _nextId++,
      sourcePage: photos.length,
      aspect: aspect,
    );
    p.corners.setAll(0, corners);
    _pages.add(p);
    _selected = _pages.length - 1;
    notifyListeners();
  }

  /// Takes in a scan left unsaved, in place of the nothing taken so far.
  void putBack(
    List<Uint8List> photos,
    List<ScanPage> pages, {
    required String name,
    required bool nameTyped,
    required String composer,
    required bool composerTyped,
    required double contrast,
    required bool blackAndWhite,
  }) {
    this.photos.addAll(photos);
    _pages.addAll(pages);
    _nextId = pages.length + 1;
    this
      ..name = name
      ..nameTyped = nameTyped
      ..composer = composer
      ..composerTyped = composerTyped
      ..contrast = contrast
      ..blackAndWhite = blackAndWhite;
    notifyListeners();
  }

  int _nextId = 1;
  int _selected = 0;

  /// 1 = unchanged; 0.5–2.
  double contrast = 1.2;
  bool blackAndWhite = false;
  String name;
  String composer = '';

  /// Typed by the user, so nothing read off the page replaces it.
  bool nameTyped = false;
  bool composerTyped = false;

  List<ScanPage> get pages => List.unmodifiable(_pages);
  int get count => _pages.length;

  /// Index of the page under review (0 when there are none).
  int get selectedIndex => _selected;
  ScanPage? get selected => _pages.isEmpty ? null : _pages[_selected];

  /// "Shutter": adds the next page of the source and selects it.
  void capture() {
    _pages.add(
      ScanPage(id: _nextId, sourcePage: (_nextId - 1) % sourcePages + 1),
    );
    _nextId++;
    _selected = _pages.length - 1;
    notifyListeners();
  }

  void select(int index) {
    _selected = index.clamp(0, _pages.isEmpty ? 0 : _pages.length - 1);
    notifyListeners();
  }

  void remove(int id) {
    final i = _pages.indexWhere((p) => p.id == id);
    if (i < 0) return;
    _pages.removeAt(i);
    if (_selected > i || _selected >= _pages.length) {
      _selected = (_selected - 1).clamp(0, _pages.length);
    }
    notifyListeners();
  }

  /// Moves page [id] to index [to].
  void move(int id, int to) {
    final from = _pages.indexWhere((p) => p.id == id);
    if (from < 0) return;
    final current = selected;
    final page = _pages.removeAt(from);
    _pages.insert(to.clamp(0, _pages.length), page);
    if (current != null) _selected = _pages.indexOf(current);
    notifyListeners();
  }

  void rotateSelected() {
    final p = selected;
    if (p == null) return;
    p.quarterTurns = (p.quarterTurns + 1) % 4;
    notifyListeners();
  }

  void moveCorner(int corner, Offset to) {
    final p = selected;
    if (p == null) return;
    p.corners[corner] = Offset(to.dx.clamp(0, 1), to.dy.clamp(0, 1));
    notifyListeners();
  }

  void setContrast(double value) {
    contrast = value;
    notifyListeners();
  }

  void toggleBlackAndWhite() {
    blackAndWhite = !blackAndWhite;
    notifyListeners();
  }

  void rename(String value) {
    name = value;
    nameTyped = true;
    notifyListeners();
  }

  void setComposer(String value) {
    composer = value;
    composerTyped = true;
    notifyListeners();
  }

  /// Takes the names read off the first page ('' : none found), where the
  /// user hasn't typed any.
  void suggest({required String title, required String composer}) {
    if (!nameTyped) {
      name = title.isEmpty ? defaultScanName(DateTime.now()) : title;
    }
    if (!composerTyped) this.composer = composer;
    notifyListeners();
  }

  /// Toast text for "Save PDF": "Saved 'Scan 30 Nov' · 3 pages".
  String savedMessage(AppLocalizations l10n) {
    final title = name.trim().isEmpty ? defaultScanName(DateTime.now()) : name;
    return l10n.scanSaved(title.trim(), count);
  }
}

/// English on purpose: the default name is saved as the new score's title
/// (user data the user can rename).
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "Scan 30 Nov".
String defaultScanName(DateTime d) => 'Scan ${d.day} ${_months[d.month - 1]}';

/// Contrast around mid-grey, optionally desaturated to black and white
/// (with an extra contrast push, like a document scanner's B&W mode).
ColorFilter scanFilter({required double contrast, required bool bw}) =>
    ColorFilter.matrix(scanMatrix(contrast: contrast, bw: bw));

/// [scanFilter]'s color matrix, which the saved page goes through too.
List<double> scanMatrix({required double contrast, required bool bw}) {
  final c = bw ? contrast * 1.8 : contrast;
  final t = 128 * (1 - c);
  if (!bw) {
    return [
      c, 0, 0, 0, t, //
      0, c, 0, 0, t, //
      0, 0, c, 0, t, //
      0, 0, 0, 1, 0, //
    ];
  }
  final r = 0.2126 * c, g = 0.7152 * c, b = 0.0722 * c;
  return [
    r, g, b, 0, t, //
    r, g, b, 0, t, //
    r, g, b, 0, t, //
    0, 0, 0, 1, 0, //
  ];
}
