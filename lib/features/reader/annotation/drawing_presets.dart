import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';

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

/// A saved pen on the annotation rail: name, color, width, opacity and how
/// its strokes end. The rail shows each as a small pen, its nib cut to
/// match the ends.
class NamedPreset {
  NamedPreset(
    this.name,
    this.color,
    this.width,
    this.opacity, {
    this.end = PenEnd.round,
  });

  String name;
  Color color;
  double width;
  double opacity;
  PenEnd end;

  bool get flat => end == PenEnd.flat;

  NamedPreset copy({String? name}) =>
      NamedPreset(name ?? this.name, color, width, opacity, end: end);

  Map<String, Object?> toJson() => {
    'name': name,
    'color': color.toARGB32(),
    'width': width,
    'opacity': opacity,
    'end': end.name,
  };

  static NamedPreset fromJson(Map<Object?, Object?> j) => NamedPreset(
    j['name']! as String,
    Color(j['color']! as int),
    (j['width']! as num).toDouble(),
    (j['opacity']! as num).toDouble(),
    // Pens saved before stroke ends were round, but the old starting
    // Highlighter pen was meant to highlight.
    end:
        PenEnd.values.asNameMap()[j['end']] ??
        (j['name'] == 'Highlighter' ? PenEnd.flat : PenEnd.round),
  );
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
