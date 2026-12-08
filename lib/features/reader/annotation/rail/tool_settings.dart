import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../../core/l10n/l10n.dart';
import '../ink/ink_style.dart';

/// How much the pen evens out a stroke's wobble.
enum Smoothing {
  off,
  low,
  medium,
  high;

  /// Points either side averaged into each point.
  int get reach => const [0, 1, 3, 6][index];

  String label(AppLocalizations l10n) => switch (this) {
    off => l10n.annotationSmoothingOff,
    low => l10n.annotationSmoothingLow,
    medium => l10n.annotationSmoothingMedium,
    high => l10n.annotationSmoothingHigh,
  };
}

/// What a drag makes with a flat-ended pen.
enum HighlightShape {
  freeform,
  rectangle,
  line;

  String label(AppLocalizations l10n) => switch (this) {
    freeform => l10n.annotationHighlightFreeform,
    rectangle => l10n.annotationHighlightRectangle,
    line => l10n.annotationHighlightLine,
  };
}

/// How the eraser picks what goes.
enum EraseMode {
  /// Rubs out what it's dragged across.
  drag,

  /// Removes everything a dragged box touches.
  box,

  /// Removes the item tapped.
  tap;

  String label(AppLocalizations l10n) => switch (this) {
    drag => l10n.annotationEraseDrag,
    box => l10n.annotationEraseBox,
    tap => l10n.annotationEraseTap,
  };
}

/// How wide the eraser rubs when dragged across.
enum EraserSize {
  small,
  medium,
  large,
  extraLarge;

  /// Its radius, as a fraction of the page width.
  double get reach => const [0.008, 0.015, 0.03, 0.05][index];

  String label(AppLocalizations l10n) => switch (this) {
    small => l10n.annotationEraserSizeSmall,
    medium => l10n.annotationEraserSizeMedium,
    large => l10n.annotationEraserSizeLarge,
    extraLarge => l10n.annotationEraserSizeExtraLarge,
  };
}

/// The color picker's views: a grid of ready colors, a hue and tone
/// spectrum, or red, green and blue sliders.
enum PickerView {
  grid,
  spectrum,
  sliders;

  String label(AppLocalizations l10n) => switch (this) {
    grid => l10n.colorPickerGrid,
    spectrum => l10n.colorPickerSpectrum,
    sliders => l10n.colorPickerSliders,
  };
}

/// The pen, text and eraser settings chosen in each tool's
/// options on the annotation rail, shared by every reader and saved with
/// the preferences. Sizes are in points on a page 800 wide.
class ToolSettings extends ChangeNotifier {
  ToolSettings();
  static final shared = ToolSettings();

  static const penSizes = (min: 1.0, max: 100.0);
  static const markerSizes = (min: 1.0, max: 200.0);
  static const textSizes = (min: 1.0, max: 350.0);
  static const lineSpacings = (min: 0.5, max: 3.0);

  /// The saved pen in hand (index into `AnnotationSession.presets`; read
  /// it through `AnnotationSession.penIndex`, which keeps it in range).
  int pen = 0;
  Smoothing smoothing = Smoothing.low;

  /// A stylus's pressure varies the pen's width.
  bool pressure = true;
  bool dashed = false;

  /// Shapes have their own color; they take the size and opacity of a
  /// round-ended pen in hand.
  Color shapeColor = const Color(0xFFDC2626);

  /// What a drag with a flat-ended pen makes.
  HighlightShape markerShape = HighlightShape.freeform;

  Color textColor = const Color(0xFF111111);
  String font = InkStyle.plain.font;
  bool bold = false;
  bool italic = false;
  double textSize = 22;

  /// Behind text; none when null.
  Color? textFill;
  bool textBorder = false;
  double lineSpacing = 1;

  /// Text boxes fit their text; off, dragging sets a box the text wraps in.
  bool autoSize = true;

  EraseMode erase = EraseMode.drag;
  EraserSize eraserSize = EraserSize.medium;

  /// Colors kept in the color picker's My colors, newest first.
  List<Color> myColors = [];
  static const myColorsMax = 18;

  /// The color picker's view last shown.
  PickerView pickerView = PickerView.grid;

  /// Puts [c] first in My colors (moving it if it's there already).
  void keepColor(Color c) => set(() {
    myColors = [
      c,
      for (final m in myColors)
        if (m.toARGB32() != c.toARGB32()) m,
    ].take(myColorsMax).toList();
  });

  void forgetColor(Color c) => set(
    () => myColors = [
      for (final m in myColors)
        if (m.toARGB32() != c.toARGB32()) m,
    ],
  );

  /// Makes [change] and tells listeners.
  void set(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// The style new text gets, wrapping at [boxWidth] when not auto-sized.
  InkStyle textStyle({double? boxWidth}) => InkStyle(
    font: font,
    bold: bold,
    italic: italic,
    fill: textFill,
    border: textBorder,
    lineSpacing: lineSpacing,
    boxWidth: autoSize ? null : boxWidth,
  );

  Map<String, Object?> toJson() => {
    'pen': pen,
    'smoothing': smoothing.name,
    'pressure': pressure,
    'dashed': dashed,
    'shapeColor': shapeColor.toARGB32(),
    'markerShape': markerShape.name,
    'textColor': textColor.toARGB32(),
    'font': font,
    'bold': bold,
    'italic': italic,
    'textSize': textSize,
    'textFill': textFill?.toARGB32(),
    'textBorder': textBorder,
    'lineSpacing': lineSpacing,
    'autoSize': autoSize,
    'erase': erase.name,
    'eraserSize': eraserSize.name,
    'myColors': [for (final c in myColors) c.toARGB32()],
    'pickerView': pickerView.name,
  };

  void fromJson(Map<String, Object?> j) {
    final d = ToolSettings();
    Color color(String k, Color or) => j[k] is int ? Color(j[k]! as int) : or;
    double size(String k, double or, ({double min, double max}) r) =>
        ((j[k] as num?)?.toDouble() ?? or).clamp(r.min, r.max);
    pen = (j['pen'] as num?)?.toInt() ?? d.pen;
    smoothing = Smoothing.values.asNameMap()[j['smoothing']] ?? d.smoothing;
    pressure = j['pressure'] as bool? ?? d.pressure;
    dashed = j['dashed'] as bool? ?? d.dashed;
    shapeColor = color('shapeColor', d.shapeColor);
    markerShape =
        HighlightShape.values.asNameMap()[j['markerShape']] ?? d.markerShape;
    textColor = color('textColor', d.textColor);
    font = inkFonts.contains(j['font']) ? j['font']! as String : d.font;
    bold = j['bold'] as bool? ?? d.bold;
    italic = j['italic'] as bool? ?? d.italic;
    textSize = size('textSize', d.textSize, textSizes);
    textFill = j['textFill'] is int ? Color(j['textFill']! as int) : null;
    textBorder = j['textBorder'] as bool? ?? d.textBorder;
    lineSpacing = size('lineSpacing', d.lineSpacing, lineSpacings);
    autoSize = j['autoSize'] as bool? ?? d.autoSize;
    erase = EraseMode.values.asNameMap()[j['erase']] ?? d.erase;
    eraserSize =
        EraserSize.values.asNameMap()[j['eraserSize']] ?? d.eraserSize;
    myColors = [
      if (j['myColors'] case final List<Object?> l)
        for (final v in l.take(myColorsMax))
          if (v is int) Color(v),
    ];
    pickerView = PickerView.values.asNameMap()[j['pickerView']] ?? d.pickerView;
    notifyListeners();
  }
}

/// [pts] with each point averaged with up to [reach] neighbours either
/// side; the ends stay put. Evens out a hand-drawn stroke's wobble.
List<Offset> smoothPoints(List<Offset> pts, int reach) {
  if (reach <= 0 || pts.length < 3) return pts;
  final out = <Offset>[pts.first];
  for (var n = 1; n < pts.length - 1; n++) {
    final r = [reach, n, pts.length - 1 - n].reduce((a, b) => a < b ? a : b);
    var sum = Offset.zero;
    for (var k = n - r; k <= n + r; k++) {
      sum += pts[k];
    }
    out.add(sum / (2 * r + 1).toDouble());
  }
  return out..add(pts.last);
}
