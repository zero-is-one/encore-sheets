import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../../../core/theme/ink_colors.dart';
import '../ink/ink_model.dart';
import 'custom_stamps.dart';
import 'stamp_image_prep.dart';
import 'stamp_kinds.dart';
import 'stamp_prefs.dart';
import 'styled_text.dart';

/// What the stamp maker makes a stamp from.
enum MakerMode { text, draw, picture }

/// What a press on the drawing area does.
enum PadTool { pen, eraser, picker }

/// How wide the drawing area counts as, in design points: line widths
/// are drawn to this scale. A saved drawing is then fitted to the stamp's
/// size (see [StampDraft.drawnInk]).
const drawPadWidth = 200.0;

/// A drawing or picture at stamp size `s` is at most `s` × this high, and
/// a drawing at most `s` × [drawWidthFor] wide, in design points: about
/// as big as the app's own stamps at that size.
const drawHeightFor = 0.8;
const drawWidthFor = 2.4;

/// Line width new drawings start with, in design points.
const drawLineWidth = 3.0;

/// The pen's widths: thin, medium and thick, in design points.
const drawLineWidths = [1.5, 3.0, 6.0];

/// The pen's colour to start with. A drawing all in it follows the stamp
/// colour when placed; one with other colours keeps them.
const drawInk = InkColors.black;

/// One line drawn on the drawing area: its points (the area's pixels),
/// colour (its alpha is the line's transparency) and width (design
/// points).
class PadStroke {
  PadStroke(this.points, this.color, this.width);

  final List<Offset> points;
  final Color color;
  final double width;

  PadStroke copy() => PadStroke([...points], color, width);

  /// The line passes within [reach] pixels of [p], given the drawing
  /// area is [k] pixels per design point.
  bool near(Offset p, double reach, double k) {
    final r = reach + width * k / 2;
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = i + 1 < points.length ? points[i + 1] : a;
      if (_toSegment(p, a, b) <= r) return true;
    }
    return false;
  }

  static double _toSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len = ab.distanceSquared;
    if (len == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }
}

/// A stamp being made in the stamp maker: typed text with its font,
/// frame and size, lines drawn on the drawing area, or a picture.
class StampDraft extends ChangeNotifier {
  StampDraft({this.text = ''})
    : _openText = text,
      mode = text.isEmpty ? MakerMode.draw : MakerMode.text;

  final String _openText;

  MakerMode mode;
  String text;
  StampFont font = StampFont.serif;
  TextFrame frame = TextFrame.none;

  /// How big the stamp is, on the stamps card's scale (see
  /// [StampPrefs.size]): the same for text, drawings and pictures.
  double size = StampPrefs.defaultSize;

  /// Lines drawn on the drawing area, and the area's size in pixels.
  final List<PadStroke> strokes = [];
  Size get pad => _pad;
  Size _pad = const Size(280, 160);

  /// The area is laid out at another width (the screen turned, the window
  /// resized): what's drawn, and in Undo and Redo, scales with it.
  set pad(Size to) {
    final k = to.width / _pad.width;
    _pad = to;
    if (k == 1 || !k.isFinite || k <= 0) return;
    for (final list in [strokes, ..._past, ..._future]) {
      for (final s in list) {
        for (final (n, p) in s.points.indexed) {
          s.points[n] = p * k;
        }
      }
    }
  }

  /// The drawing area's tool, and the pen's colour, transparency (as
  /// alpha) and width in design points.
  PadTool padTool = PadTool.pen;
  HSVColor pen = HSVColor.fromColor(drawInk);
  double penAlpha = 1;
  double penWidth = drawLineWidth;

  Color get penColor => pen.withAlpha(penAlpha).toColor();

  /// Earlier and undone states of [strokes], for Undo and Redo.
  final List<List<PadStroke>> _past = [];
  final List<List<PadStroke>> _future = [];

  /// The picture as chosen, and as it will be saved.
  Uint8List? source;
  PreparedImage? picture;
  bool inkOnly = true;
  bool preparing = false;

  /// The chosen file wasn't a picture, or nothing was left of it.
  bool pictureFailed = false;

  /// How much of a photo's paper is taken away, 0 to 1, and how many
  /// quarter turns clockwise the picture is turned.
  double paper = 0.5;
  int turns = 0;

  /// The name typed; empty gives a default (see [save]).
  String name = '';

  /// Something was made that closing would lose.
  bool get begun =>
      strokes.isNotEmpty ||
      source != null ||
      text.trim() != _openText.trim() ||
      name.trim().isNotEmpty ||
      // A stamp of the text it opened with, but styled.
      (text.trim().isNotEmpty &&
          (font != StampFont.serif ||
              frame != TextFrame.none ||
              size != StampPrefs.defaultSize));

  void set(VoidCallback change) {
    change();
    notifyListeners();
  }

  StyledText get styled => StyledText(text.trim(), font: font, frame: frame);

  bool get canSave => switch (mode) {
    MakerMode.text => text.trim().isNotEmpty,
    MakerMode.draw => strokes.any((s) => s.points.isNotEmpty),
    MakerMode.picture => picture != null && !preparing,
  };

  bool get canUndo => _past.isNotEmpty;
  bool get canRedo => _future.isNotEmpty;

  /// Pixels of the drawing area per design point.
  double get padScale => pad.width / drawPadWidth;

  /// Some line is in a colour other than [drawInk] (or see-through), so
  /// the stamp keeps its colours when placed.
  bool get keepsColours =>
      strokes.any((s) => s.color.toARGB32() != drawInk.toARGB32());

  List<PadStroke> _copy() => [for (final s in strokes) s.copy()];

  /// Before a change to [strokes]: one undo step.
  void _remember() {
    _past.add(_copy());
    _future.clear();
  }

  /// The press on the drawing area still draws or erases: not once Undo,
  /// Redo or Clear changed the lines under it.
  bool _pressing = false;

  void startStroke(Offset p) => set(() {
    _pressing = true;
    _remember();
    strokes.add(PadStroke([p], penColor, penWidth));
  });

  void extendStroke(Offset p) {
    if (!_pressing || strokes.isEmpty) return;
    set(() => strokes.last.points.add(p));
  }

  /// An eraser drag starts: one undo step for all it rubs out.
  void startErase(Offset p) {
    _pressing = true;
    _remember();
    eraseAt(p);
  }

  /// Removes the lines the eraser touches at [p].
  void eraseAt(Offset p) {
    if (!_pressing) return;
    final before = strokes.length;
    strokes.removeWhere((s) => s.near(p, 10, padScale));
    if (strokes.length != before) notifyListeners();
  }

  /// The pen takes the colour, transparency and width of the line at [p]
  /// (the top one), and the pen is chosen again.
  void pickAt(Offset p) => set(() {
    _pressing = false;
    for (final s in strokes.reversed) {
      if (!s.near(p, 12, padScale)) continue;
      pen = HSVColor.fromColor(s.color.withAlpha(255));
      penAlpha = s.color.a;
      penWidth = s.width;
      break;
    }
    padTool = PadTool.pen;
  });

  void clearDrawing() {
    if (strokes.isEmpty) return;
    set(() {
      _pressing = false;
      _remember();
      strokes.clear();
    });
  }

  void undo() {
    if (_past.isEmpty) return;
    set(() {
      _pressing = false;
      _future.add(_copy());
      strokes
        ..clear()
        ..addAll(_past.removeLast());
    });
  }

  void redo() {
    if (_future.isEmpty) return;
    set(() {
      _pressing = false;
      _past.add(_copy());
      strokes
        ..clear()
        ..addAll(_future.removeLast());
    });
  }

  /// Back to how the maker opened: the text it opened with, nothing
  /// drawn or chosen, the pen as it starts.
  void revert() => set(() {
    text = _openText;
    mode = _openText.isEmpty ? MakerMode.draw : MakerMode.text;
    font = StampFont.serif;
    frame = TextFrame.none;
    size = StampPrefs.defaultSize;
    _pressing = false;
    strokes.clear();
    _past.clear();
    _future.clear();
    padTool = PadTool.pen;
    pen = HSVColor.fromColor(drawInk);
    penAlpha = 1;
    penWidth = drawLineWidth;
    source = null;
    preparing = false;
    picture = null;
    pictureFailed = false;
    inkOnly = true;
    paper = 0.5;
    turns = 0;
    name = '';
  });

  /// The lines' box on the drawing area, line widths included, and the
  /// design points a pixel of it is worth once fitted to [size]. Null
  /// with nothing drawn.
  ({Rect box, double scale})? get drawFit {
    Rect? box;
    for (final st in strokes) {
      final r = st.width * padScale / 2;
      for (final p in st.points) {
        final dot = Rect.fromCircle(center: p, radius: r);
        box = box?.expandToInclude(dot) ?? dot;
      }
    }
    if (box == null) return null;
    final scale = [
      size * drawHeightFor / box.height,
      size * drawWidthFor / box.width,
    ].reduce((a, b) => a < b ? a : b);
    return (box: box, scale: scale);
  }

  /// The lines as ink, fitted to [size], in fractions of a Letter-shaped
  /// page (800 × 1035), the frame saved stamps are kept in
  /// (`InkItem.bounds`).
  List<InkItem> get drawnInk {
    final fit = drawFit;
    if (fit == null) return const [];
    final k = fit.scale;
    // Line widths are design points on the drawing area's scale.
    final w = k * padScale;
    return [
      for (final s in strokes)
        if (s.points.isNotEmpty)
          InkItem(
            kind: InkKind.pen,
            layer: 0,
            color: s.color.withAlpha(255),
            opacity: s.color.a,
            width: s.width * w,
            points: [
              for (final p in s.points) Offset(p.dx * k / 800, p.dy * k / 1035),
            ],
          ),
    ];
  }

  /// Font size of the text stamp, in design points.
  double get textSize => stampFontSize(styled.id, size);

  /// How high the picture is placed, in design points.
  double get pictureHeight => size * drawHeightFor;

  /// Saves the stamp to [stamps]. With no name typed it's called by its
  /// text, or [drawingName] / [pictureName].
  CustomStamp save(
    CustomStamps stamps, {
    required String drawingName,
    required String pictureName,
  }) {
    final typed = name.trim();
    switch (mode) {
      case MakerMode.text:
        return stamps.add(typed.isEmpty ? text.trim() : typed, [
          InkItem(
            kind: InkKind.stamp,
            layer: 0,
            color: const Color(0xFF000000),
            width: textSize,
            points: const [Offset.zero],
            text: styled.id,
          ),
        ]);
      case MakerMode.draw:
        return stamps.add(
          typed.isEmpty ? drawingName : typed,
          drawnInk,
          keepColours: keepsColours,
        );
      case MakerMode.picture:
        final p = picture!;
        return stamps.addImage(
          typed.isEmpty ? pictureName : typed,
          p.png,
          p.aspect,
          tint: inkOnly,
          height: pictureHeight,
        );
    }
  }
}

/// The stamp maker's draft while it's open; null when it's closed.
final stampMaker = ValueNotifier<StampDraft?>(null);
