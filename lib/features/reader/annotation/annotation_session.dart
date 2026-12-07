import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import 'drawing_presets.dart';
import 'ink/ink_model.dart';
import 'rail/tool_settings.dart';
import 'ruler/ruler_guide.dart';

/// The bar's three quick colors.
const quickColors = <Color>[
  Color(0xFF111111),
  Color(0xFFDC2626),
  Color(0xFF2563EB),
];

/// What the Shapes tool draws, in the order its options show them.
enum ShapeKind {
  line(ShapeGroup.lines),
  arrow(ShapeGroup.lines),
  twoWay(ShapeGroup.lines),
  dashed(ShapeGroup.lines),
  rectangle(ShapeGroup.outlines),
  rounded(ShapeGroup.outlines),
  ellipse(ShapeGroup.outlines),
  tick(ShapeGroup.outlines),
  crescendo(ShapeGroup.music),
  diminuendo(ShapeGroup.music),
  slur(ShapeGroup.music),
  bracket(ShapeGroup.music),
  volta(ShapeGroup.music);

  const ShapeKind(this.group);

  /// The heading it's shown under.
  final ShapeGroup group;

  String label(AppLocalizations l10n) => switch (this) {
    line => l10n.annotationShapeLine,
    arrow => l10n.annotationShapeArrow,
    twoWay => l10n.annotationShapeTwoWay,
    dashed => l10n.annotationShapeDashed,
    rectangle => l10n.annotationShapeBox,
    rounded => l10n.annotationShapeRounded,
    ellipse => l10n.annotationShapeCircle,
    tick => l10n.annotationShapeTick,
    crescendo => l10n.annotationShapeCrescendo,
    diminuendo => l10n.annotationShapeDiminuendo,
    slur => l10n.annotationShapeSlur,
    bracket => l10n.annotationShapeBracket,
    volta => l10n.annotationShapeVolta,
  };
}

/// The headings of the Shapes tool's options.
enum ShapeGroup {
  lines,
  outlines,
  music;

  String label(AppLocalizations l10n) => switch (this) {
    lines => l10n.annotationShapesLines,
    outlines => l10n.annotationShapesOutlines,
    music => l10n.annotationShapesMusic,
  };
}

/// Drawing tools. Which sit on the rail is the user's choice
/// (`RailPrefs.tools`); the rest are in the More menu.
enum AnnotationTool {
  pencil,
  highlighter,
  eraser,
  stamps,
  shapes,
  text,
  select,
}

/// A named layer of markings (Teacher, Fingering, Performance…).
class AnnotationLayer {
  AnnotationLayer(this.name, {this.visible = true, int? id})
    : id = id ?? AnnotationSession.newLayerId();

  /// Stored on each ink item, so ink stays on its layer when others are
  /// added, moved or deleted.
  final int id;
  String name;
  bool visible;
}

/// A rectangle on a page, in page fractions. Pages are 0-based.
typedef PageRect = ({int page, Rect rect});

/// The state of one annotation session in the reader: the tool, what the
/// rail's panels show, and work in progress on the page (a
/// selection box, copied printed music or ink), and the pen. Pens and
/// layers are app-wide and saved with the preferences.
class AnnotationSession extends ChangeNotifier {
  AnnotationTool tool = AnnotationTool.pencil;

  /// Select picks printed music instead of ink.
  bool printed = false;

  /// The Layers popover is open beside the rail.
  bool layersOpen = false;

  /// The chosen tool's options are showing beside the rail (tap the
  /// chosen tool again to show or hide them).
  bool optionsOpen = false;

  /// The More menu, or the Customize toolbar list it leads to, is open.
  bool moreOpen = false;
  bool customizing = false;

  /// The saved pen being edited (index into [presets]); -1 for a new one.
  int? editingPen;

  /// The color picker shows beside the pen's options.
  bool colorPickerOpen = false;

  /// The pen's Stroke section (smoothing, pressure, dashes) is unfolded.
  bool strokeOpen = false;

  /// While set, a tap on the page takes the color of the ink under it and
  /// hands it here instead of drawing (the color picker's Pick from page).
  ValueChanged<Color>? onPickColor;

  /// The box drawn with Select, and the printed music copied from it.
  PageRect? selection;
  PageRect? copied;

  /// The score's ink (set by the reader) and the undo step this session
  /// started at, for Discard changes.
  ScoreInk? ink;
  int startedAt = 0;

  /// Called by the page when a stylus touches or lifts (the reader uses
  /// them to return to reading after the stylus is put down).
  VoidCallback? onStylusDown;
  VoidCallback? onStylusUp;

  /// The saved pen last chosen (index into [presets]), until the pen's
  /// color, size or opacity is changed.
  int? preset;

  /// The ruler shows over the page (Ruler in the rail's More menu), placed
  /// and turned as [rulerGuide] says. Strokes started near its edges run
  /// along them; others stop at it.
  bool ruler = false;
  final rulerGuide = RulerGuide();
  ShapeKind shape = ShapeKind.line;

  /// How far down the screen the reader's controls reach while marking
  /// up (global logical pixels): the stamp magnifier stays below them.
  double topInset = 0;

  /// The stamp the Stamps tool places: a palette id (see `stamps.dart`).
  String stamp = 'smufl:accidentalFlat';

  /// Ink chosen with Select › Ink (indexes on [inkPage]), and ink copied
  /// from it, waiting to be pasted.
  int? inkPage;
  Set<int> inkSelection = {};
  List<InkItem>? copiedInk;

  /// Color, width and opacity new pen strokes get (the Pencil's options).
  ({Color color, double width, double opacity}) get pen {
    final t = ToolSettings.shared;
    return (color: t.penColor, width: t.penSize, opacity: t.penOpacity);
  }

  /// Shapes: their own color, at the pen's size and opacity.
  ({Color color, double width, double opacity}) get shapePen {
    final t = ToolSettings.shared;
    return (color: t.shapeColor, width: t.penSize, opacity: t.penOpacity);
  }

  /// The highlighter: its own color and size, see-through.
  ({Color color, double width, double opacity}) get marker {
    final t = ToolSettings.shared;
    return (color: t.markerColor, width: t.markerSize, opacity: 0.4);
  }

  /// Loads saved pen [i] into the pen.
  void usePreset(int i) {
    final p = presets[i];
    ToolSettings.shared.set(() {
      ToolSettings.shared
        ..penColor = p.color
        ..penSize = p.width.clamp(
          ToolSettings.penSizes.min,
          ToolSettings.penSizes.max,
        )
        ..penOpacity = p.opacity;
    });
    update(() => preset = i);
  }

  /// Saved pens, shared by every reader.
  static final presets = startingPresets();

  /// Layers, shared by every reader; [activeLayer] receives new ink. A new
  /// install starts with one, Performance; saved layers replace it (see
  /// `PrefsStore`). It keeps id 0, the old first default, so ink drawn
  /// before layers were ever saved stays on a shown layer.
  static final layers = <AnnotationLayer>[defaultLayer()];
  static AnnotationLayer defaultLayer() =>
      AnnotationLayer('Performance', id: 0);
  static int activeLayer = 0;

  /// Id of the layer new ink goes on.
  static int get activeLayerId =>
      layers.isEmpty ? 0 : layers[activeLayer.clamp(0, layers.length - 1)].id;

  static int newLayerId() =>
      [-1, for (final l in layers) l.id].reduce((a, b) => a > b ? a : b) + 1;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void choose(AnnotationTool t) => update(() {
    colorPickerOpen = false;
    onPickColor = null;
    // Stamps, Shapes and Select are picked from their options, so those
    // show straight away.
    optionsOpen =
        t == AnnotationTool.stamps ||
        t == AnnotationTool.shapes ||
        t == AnnotationTool.select;
    tool = t;
    if (t != AnnotationTool.select) {
      selection = null;
      inkSelection = {};
    }
  });

  /// A tool on the rail was tapped: a new tool is chosen; the chosen one
  /// shows or hides its options. Either way other popovers close.
  void tapTool(AnnotationTool t) {
    closePopovers();
    if (t != tool) return choose(t);
    update(() => optionsOpen = !optionsOpen);
  }

  /// Closes the More menu, Customize toolbar, Layers, the pen editor and
  /// the color picker.
  void closePopovers() {
    moreOpen = false;
    customizing = false;
    layersOpen = false;
    editingPen = null;
    colorPickerOpen = false;
    onPickColor = null;
  }
}
