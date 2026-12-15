import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/ink_colors.dart';
import 'rail/tool_settings.dart';

/// How a saved pen's strokes end. Round ends draw like a pen; flat ends
/// draw like a highlighter: see-through ink laid under the music, cut
/// square at the ends.
enum PenEnd {
  round,
  flat;

  String label(AppLocalizations l10n) => switch (this) {
    round => l10n.penEndRound,
    flat => l10n.penEndFlat,
  };
}

/// What a drag with a saved pen draws: the line followed by hand, a box
/// (filled with flat ends, outlined with round ones), or a straight line
/// from where the drag starts to where it ends.
enum PenDraws {
  freehand,
  box,
  line;

  String label(AppLocalizations l10n) => switch (this) {
    freehand => l10n.annotationHighlightFreeform,
    box => l10n.annotationHighlightRectangle,
    line => l10n.annotationHighlightLine,
  };
}

/// A saved pen on the annotation rail: name, color, width, opacity, how
/// its strokes end, what a drag draws, and (for freehand strokes) dashes,
/// smoothing and stylus pressure. The rail shows each as a small pen, its
/// nib cut to match the ends.
class NamedPreset {
  NamedPreset(
    this.name,
    this.color,
    this.width,
    this.opacity, {
    this.end = PenEnd.round,
    this.draws = PenDraws.freehand,
    this.dashed = false,
    this.smoothing = Smoothing.low,
    this.pressure = true,
    this.starts = false,
  });

  String name;
  Color color;
  double width;
  double opacity;
  PenEnd end;
  PenDraws draws;

  /// Drawn in dashes; only freehand strokes are.
  bool dashed;
  Smoothing smoothing;

  /// A stylus's pressure varies the stroke's width.
  bool pressure;

  /// Markup always starts with this pen (one pen at most: set it through
  /// `AnnotationSession.startWith`). A copy doesn't take it over.
  bool starts;

  bool get flat => end == PenEnd.flat;

  /// Its strokes are dashed: set, and drawn freehand.
  bool get dashes => dashed && draws == PenDraws.freehand;

  NamedPreset copy({String? name}) => NamedPreset(
    name ?? this.name,
    color,
    width,
    opacity,
    end: end,
    draws: draws,
    dashed: dashed,
    smoothing: smoothing,
    pressure: pressure,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'color': color.toARGB32(),
    'width': width,
    'opacity': opacity,
    'end': end.name,
    'draws': draws.name,
    'dashed': dashed,
    'smoothing': smoothing.name,
    'pressure': pressure,
    'starts': starts,
  };

  /// A saved pen.
  static NamedPreset fromJson(Map<Object?, Object?> j) => NamedPreset(
    j['name']! as String,
    Color(j['color']! as int),
    (j['width']! as num).toDouble(),
    (j['opacity']! as num).toDouble(),
    end: PenEnd.values.asNameMap()[j['end']] ?? PenEnd.round,
    draws: PenDraws.values.asNameMap()[j['draws']] ?? PenDraws.freehand,
    dashed: j['dashed'] as bool? ?? false,
    smoothing: Smoothing.values.asNameMap()[j['smoothing']] ?? Smoothing.low,
    pressure: j['pressure'] as bool? ?? true,
    starts: j['starts'] as bool? ?? false,
  );
}

/// The saved pens a new install starts with. Names are saved and
/// renamable by the user, so they stay in English.
List<NamedPreset> startingPresets() => <NamedPreset>[
  NamedPreset('Black pen', InkColors.black, 2, 1),
  NamedPreset('Red pen', InkColors.red, 2.5, 1),
  NamedPreset('Highlighter', InkColors.yellow, 14, 0.4, end: PenEnd.flat),
  NamedPreset('Blue pen', InkColors.blue, 2, 1),
];

/// The pen's ready colors (the pen options and the Text tool); any other
/// comes from the color picker.
const penColors = [
  InkColors.black,
  InkColors.gray,
  InkColors.red,
  InkColors.blue,
  InkColors.purple,
  InkColors.teal,
  InkColors.yellow,
  InkColors.pink,
];
