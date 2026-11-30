import 'package:material_ui/material_ui.dart';

import 'drawing_presets.dart';

/// Drawing tools. The first three are always on the bar; the rest live in
/// the More row. [link] places a repeat / coda jump.
enum AnnotationTool {
  pencil,
  highlighter,
  eraser,
  stamps,
  shapes,
  text,
  select,
  link,
}

/// A named layer of markings (Teacher, Fingering, Performance…).
class AnnotationLayer {
  AnnotationLayer(this.name, {this.visible = true});

  String name;
  bool visible;
}

/// A rectangle on a page, in page fractions. Pages are 0-based.
typedef PageRect = ({int page, Rect rect});

/// The state of one annotation session in the reader: the tool, what the
/// More-row panels show, and work in progress on the page (a jump link's
/// start, a selection box, copied printed music). Pens and layers are
/// app-wide for this run of the app.
class AnnotationSession extends ChangeNotifier {
  AnnotationTool tool = AnnotationTool.pencil;

  /// Select picks printed music instead of ink.
  bool printed = false;

  /// The Layers popover is open under the bar.
  bool layersOpen = false;

  /// The saved pen being edited (index into [presets]); -1 for a new one.
  int? editingPen;

  /// A jump link waiting for its destination: where it starts.
  ({int page, Offset at})? linkStart;

  /// The box drawn with Select, and the printed music copied from it.
  PageRect? selection;
  PageRect? copied;

  /// Saved pens, shared by every reader.
  static final presets = <NamedPreset>[...samplePresets];

  /// Layers, shared by every reader; [activeLayer] receives new ink.
  static final layers = <AnnotationLayer>[
    AnnotationLayer('Teacher'),
    AnnotationLayer('Fingering'),
    AnnotationLayer('Performance'),
  ];
  static int activeLayer = 0;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void choose(AnnotationTool t) => update(() {
    tool = t;
    if (t != AnnotationTool.link) linkStart = null;
    if (t != AnnotationTool.select) selection = null;
  });
}
