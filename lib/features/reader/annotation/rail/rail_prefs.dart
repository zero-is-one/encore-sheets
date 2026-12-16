import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show Axis, AxisDirection, IconData, Offset;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../../core/l10n/l10n.dart';
import '../annotation_session.dart';
import 'rail_dock.dart';

/// The annotation rail's own settings, saved with the preferences: where
/// it sits and which way it runs, which tools it carries (the rest are in More), and which
/// [RailExtra]s it carries besides.
class RailPrefs extends ChangeNotifier {
  RailPrefs._();
  static final shared = RailPrefs._();

  static const defaultTools = [
    AnnotationTool.pencil,
    AnnotationTool.eraser,
    AnnotationTool.stamps,
    AnnotationTool.shapes,
    AnnotationTool.text,
    AnnotationTool.select,
  ];

  /// Where the rail sits, as fractions of the room it can move in: 0 is
  /// the left (top) edge, 1 the right (bottom). Fractions keep it in the
  /// same place when the area changes size.
  Offset at = defaultAt;

  /// Flat along the top, in the middle.
  static const defaultAt = Offset(0.5, 0);
  static const defaultAxis = Axis.horizontal;

  /// Where it used to start: upright, halfway down the right edge.
  static const _oldDefaultAt = Offset(1, 0.5);

  /// Upright, or lying flat.
  Axis axis = defaultAxis;

  /// In the right half of the screen.
  bool get right => at.dx >= 0.5;

  /// The way to the middle of the page, on screen: the pens point there
  /// and the panels open there.
  AxisDirection get toPage => axis == Axis.vertical
      ? (right ? AxisDirection.left : AxisDirection.right)
      : (at.dy >= 0.5 ? AxisDirection.up : AxisDirection.down);

  /// The edge the rail sits against, or null while it floats.
  RailEdge? get edge => switch ((axis, at)) {
    (Axis.vertical, Offset(dx: 0)) => RailEdge.left,
    (Axis.vertical, Offset(dx: 1)) => RailEdge.right,
    (Axis.horizontal, Offset(dy: 0)) => RailEdge.top,
    (Axis.horizontal, Offset(dy: 1)) => RailEdge.bottom,
    _ => null,
  };

  /// Puts the rail at [to], [along] that edge, turned to suit it.
  void dock(RailEdge to, double along) {
    axis = to.axis;
    at = to.at(along.clamp(0, 1));
    notifyListeners();
  }

  void moveTo(Offset o) {
    final c = Offset(o.dx.clamp(0, 1), o.dy.clamp(0, 1));
    if (c == at) return;
    at = c;
    notifyListeners();
  }

  /// The tools on the rail, in [AnnotationTool] order. Never empty.
  final List<AnnotationTool> tools = [...defaultTools];

  bool shows(AnnotationTool t) => tools.contains(t);

  /// Puts [t] on the rail or takes it off; the last tool stays.
  void toggle(AnnotationTool t) {
    if (tools.contains(t)) {
      if (tools.length == 1) return;
      tools.remove(t);
    } else {
      tools
        ..add(t)
        ..sort((a, b) => a.index - b.index);
    }
    notifyListeners();
  }

  /// The extras on the rail, in [RailExtra] order. None to begin with:
  /// they stay in More.
  final List<RailExtra> extras = [];

  bool showsExtra(RailExtra e) => extras.contains(e);

  /// Puts [e] on the rail or takes it off.
  void toggleExtra(RailExtra e) {
    if (!extras.remove(e)) {
      extras
        ..add(e)
        ..sort((a, b) => a.index - b.index);
    }
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'x': at.dx,
    'y': at.dy,
    'flat': axis == Axis.horizontal,
    'tools': [for (final t in tools) t.name],
    'extras': [for (final e in extras) e.name],
  };

  void fromJson(Map<String, Object?> j) {
    // Older saves had only an upright rail, and the oldest kept only its
    // edge.
    final edge = (j['right'] as bool? ?? true) ? 1.0 : 0.0;
    final x = (j['x'] as num?)?.toDouble() ?? edge;
    final y = (j['y'] as num?)?.toDouble() ?? _oldDefaultAt.dy;
    at = Offset(x.clamp(0, 1), y.clamp(0, 1));
    final flat = j['flat'] as bool?;
    axis = flat ?? false ? Axis.horizontal : Axis.vertical;
    // Never moved from where it used to start: it starts in the new place.
    if (flat == null && at == _oldDefaultAt) {
      at = defaultAt;
      axis = defaultAxis;
    }
    final names = AnnotationTool.values.asNameMap();
    final saved = [for (final n in (j['tools'] as List?) ?? const []) ?names[n]]
      ..sort((a, b) => a.index - b.index);
    // Saves from before extras kept Shapes and Select in More by default;
    // they join the rail as on a new install.
    if (saved.isNotEmpty && !j.containsKey('extras')) {
      saved
        ..addAll(const [AnnotationTool.shapes, AnnotationTool.select])
        ..sort((a, b) => a.index - b.index);
    }
    tools
      ..clear()
      ..addAll(saved.isEmpty ? defaultTools : saved.toSet());
    final extraNames = RailExtra.values.asNameMap();
    extras
      ..clear()
      ..addAll(
        {for (final n in (j['extras'] as List?) ?? const []) ?extraNames[n]}
            .toList()
          ..sort((a, b) => a.index - b.index),
      );
    notifyListeners();
  }
}

/// How each tool shows on the rail and in menus.
extension AnnotationToolLook on AnnotationTool {
  /// Null for Stamps, which shows the stamp it places on the rail and a
  /// flat sign in menus.
  IconData? get icon => switch (this) {
    AnnotationTool.pencil => TablerIcons.pencil,
    AnnotationTool.eraser => TablerIcons.eraser,
    AnnotationTool.stamps => null,
    AnnotationTool.shapes => TablerIcons.vector_spline,
    AnnotationTool.text => TablerIcons.typography,
    AnnotationTool.select => TablerIcons.marquee_2,
  };

  String label(AppLocalizations l10n) => switch (this) {
    AnnotationTool.pencil => l10n.annotationToolPens,
    AnnotationTool.eraser => l10n.annotationToolEraser,
    AnnotationTool.stamps => l10n.annotationToolStamps,
    AnnotationTool.shapes => l10n.annotationToolShapes,
    AnnotationTool.text => l10n.annotationToolText,
    AnnotationTool.select => l10n.annotationToolSelect,
  };
}

/// What the rail can carry besides tools, when ticked in Customize
/// toolbar; left off, they're in More.
enum RailExtra { ruler, layers }

/// How each extra shows on the rail and in menus.
extension RailExtraLook on RailExtra {
  IconData get icon => switch (this) {
    RailExtra.ruler => TablerIcons.ruler_2,
    RailExtra.layers => TablerIcons.stack_2,
  };

  String label(AppLocalizations l10n) => switch (this) {
    RailExtra.ruler => l10n.annotationRuler,
    RailExtra.layers => l10n.annotationLayers,
  };
}
