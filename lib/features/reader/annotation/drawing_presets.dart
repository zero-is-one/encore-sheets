import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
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
  };

  /// A saved pen. Pens saved while dashes, smoothing and pressure were
  /// shared by every pen take them from [legacy] (the old tool settings):
  /// round pens their dashes, smoothing and pressure, flat ones what a
  /// drag made.
  static NamedPreset fromJson(
    Map<Object?, Object?> j, {
    Map<Object?, Object?> legacy = const {},
  }) {
    // Pens saved before stroke ends were round, but the old starting
    // Highlighter pen was meant to highlight.
    final end =
        PenEnd.values.asNameMap()[j['end']] ??
        (j['name'] == 'Highlighter' ? PenEnd.flat : PenEnd.round);
    final flat = end == PenEnd.flat;
    final oldDraws = switch (legacy['markerShape']) {
      'rectangle' when flat => PenDraws.box,
      'line' when flat => PenDraws.line,
      _ => PenDraws.freehand,
    };
    return NamedPreset(
      j['name']! as String,
      Color(j['color']! as int),
      (j['width']! as num).toDouble(),
      (j['opacity']! as num).toDouble(),
      end: end,
      draws: PenDraws.values.asNameMap()[j['draws']] ?? oldDraws,
      dashed:
          j['dashed'] as bool? ??
          (!flat && legacy['dashed'] == true),
      smoothing:
          Smoothing.values.asNameMap()[j['smoothing'] ??
              legacy['smoothing']] ??
          Smoothing.low,
      pressure: j['pressure'] as bool? ?? legacy['pressure'] as bool? ?? true,
    );
  }
}

/// The saved pens a new install starts with. Names are saved and
/// renamable by the user, so they stay in English.
List<NamedPreset> startingPresets() => <NamedPreset>[
  NamedPreset('Black pen', const Color(0xFF111111), 2, 1),
  NamedPreset('Red pen', const Color(0xFFDC2626), 2.5, 1),
  NamedPreset(
    'Highlighter',
    const Color(0xFFFACC15),
    14,
    0.4,
    end: PenEnd.flat,
  ),
  NamedPreset('Blue pen', const Color(0xFF2563EB), 2, 1),
];

/// The pen's ready colors (the pen options and the Text tool); any other
/// comes from the color picker.
const penColors = [
  Color(0xFF111111),
  Color(0xFF9CA3AF),
  Color(0xFFDC2626),
  Color(0xFF2563EB),
  Color(0xFF6D5BD0),
  Color(0xFF14B8A6),
  Color(0xFFFACC15),
  Color(0xFFF472B6),
];
