import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../../core/l10n/l10n.dart';
import '../ink/ink_style.dart';
import 'text_look.dart';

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

  /// Shapes have their own color and opacity; they take the size of a
  /// round-ended pen in hand.
  Color shapeColor = const Color(0xFFDC2626);
  double shapeOpacity = 1;
  static const shapeOpacities = (min: 0.1, max: 1.0);

  /// The Shapes options show their opacity and color tray.
  bool shapeTrayOpen = true;

  /// What a drag with a flat-ended pen makes.
  HighlightShape markerShape = HighlightShape.freeform;

  /// How new text looks (see [TextLook] for each).
  Color textColor = const Color(0xFF111111);
  double textOpacity = 1;
  String font = InkStyle.plain.font;
  bool bold = false;
  bool italic = false;
  InkAlign textAlign = InkAlign.left;
  double textSize = 18;

  /// Behind text; none when null.
  Color? textFill;
  bool textBorder = false;
  double textBorderWidth = 1;
  Color textBorderColor = const Color(0xFF111111);
  double lineSpacing = 1;

  /// Text boxes fit their text; off, a tap gives a box of a standard
  /// width and a drag sets the box.
  bool autoSize = true;

  /// In a fixed box, words wrap at its width ("Wrap in box"); off, the box
  /// widens to the longest line ("Fit text").
  bool textWrap = true;

  /// Text styles saved under a name, in the order saved.
  List<TextFavourite> textFavourites = [];

  /// After placing a stamp or finishing a new text, Select picks it up,
  /// ready to move or resize.
  bool selectAfterCreate = true;

  /// Select › Ink draws a freehand lasso; off, a box.
  bool lasso = false;

  /// The user has moved a selection once, so Select stops showing how to
  /// make and move one.
  bool selectHintSeen = false;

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

  /// How new text looks.
  TextLook get textLook => TextLook(
    color: textColor,
    opacity: textOpacity,
    size: textSize,
    font: font,
    bold: bold,
    italic: italic,
    align: textAlign,
    fill: textFill,
    border: textBorder,
    borderWidth: textBorderWidth,
    borderColor: textBorderColor,
    autoSize: autoSize,
    wrap: textWrap,
    lineSpacing: lineSpacing,
  );

  set textLook(TextLook l) => set(() {
    textColor = l.color;
    textOpacity = l.opacity;
    textSize = l.size;
    font = l.font;
    bold = l.bold;
    italic = l.italic;
    textAlign = l.align;
    textFill = l.fill;
    textBorder = l.border;
    textBorderWidth = l.borderWidth;
    textBorderColor = l.borderColor;
    autoSize = l.autoSize;
    textWrap = l.wrap;
    lineSpacing = l.lineSpacing;
  });

  Map<String, Object?> toJson() => {
    'pen': pen,
    'smoothing': smoothing.name,
    'pressure': pressure,
    'dashed': dashed,
    'shapeColor': shapeColor.toARGB32(),
    'shapeOpacity': shapeOpacity,
    'shapeTray': shapeTrayOpen,
    'markerShape': markerShape.name,
    'textColor': textColor.toARGB32(),
    'textOpacity': textOpacity,
    'font': font,
    'bold': bold,
    'italic': italic,
    'textAlign': textAlign.name,
    'textSize': textSize,
    'textFill': textFill?.toARGB32(),
    'textBorder': textBorder,
    'textBorderWidth': textBorderWidth,
    'textBorderColor': textBorderColor.toARGB32(),
    'lineSpacing': lineSpacing,
    'autoSize': autoSize,
    'textWrap': textWrap,
    'textFavourites': [
      for (final f in textFavourites) {'name': f.name, ...f.look.toJson()},
    ],
    'selectAfterCreate': selectAfterCreate,
    'lasso': lasso,
    'selectHintSeen': selectHintSeen,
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
    shapeOpacity = size('shapeOpacity', d.shapeOpacity, shapeOpacities);
    shapeTrayOpen = j['shapeTray'] as bool? ?? d.shapeTrayOpen;
    markerShape =
        HighlightShape.values.asNameMap()[j['markerShape']] ?? d.markerShape;
    textColor = color('textColor', d.textColor);
    textOpacity = size('textOpacity', d.textOpacity, (min: 0.01, max: 1));
    font = inkFonts.contains(j['font']) ? j['font']! as String : d.font;
    bold = j['bold'] as bool? ?? d.bold;
    italic = j['italic'] as bool? ?? d.italic;
    textAlign = InkAlign.values.asNameMap()[j['textAlign']] ?? d.textAlign;
    textSize = size('textSize', d.textSize, textSizes);
    textFill = j['textFill'] is int ? Color(j['textFill']! as int) : null;
    textBorder = j['textBorder'] as bool? ?? d.textBorder;
    textBorderWidth = size(
      'textBorderWidth',
      d.textBorderWidth,
      TextLook.borderWidths,
    );
    textBorderColor = color('textBorderColor', d.textBorderColor);
    lineSpacing = size('lineSpacing', d.lineSpacing, lineSpacings);
    autoSize = j['autoSize'] as bool? ?? d.autoSize;
    textWrap = j['textWrap'] as bool? ?? d.textWrap;
    textFavourites = [
      if (j['textFavourites'] case final List<Object?> l)
        for (final f in l)
          if (f case final Map<String, Object?> m when m['name'] is String)
            (name: m['name']! as String, look: TextLook.fromJson(m)),
    ];
    selectAfterCreate = j['selectAfterCreate'] as bool? ?? d.selectAfterCreate;
    lasso = j['lasso'] as bool? ?? d.lasso;
    selectHintSeen = j['selectHintSeen'] as bool? ?? d.selectHintSeen;
    erase = EraseMode.values.asNameMap()[j['erase']] ?? d.erase;
    eraserSize = EraserSize.values.asNameMap()[j['eraserSize']] ?? d.eraserSize;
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
