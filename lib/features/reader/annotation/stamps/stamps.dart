import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/pdf/page_shape.dart';
import '../ink/ink_model.dart';
import '../ink/ink_page_space.dart';
import 'custom_stamps.dart';
import 'smufl_glyphs.g.dart';
import 'stamp_catalog.dart';
import 'stamp_prefs.dart';

export 'custom_stamps.dart';
export 'smufl_glyph.dart';
export 'stamp_catalog.dart';
export 'stamp_images.dart';
export 'stamp_kinds.dart';
export 'stamp_prefs.dart';
export 'styled_text.dart';

/// What search matches a stamp on: its text or SMuFL description, and
/// its extra terms.
String stampSearchText(StampDef s) => switch (s) {
  GlyphStamp(:final name) =>
    '${smuflGlyphs[name]?.description ?? name} ${s.terms}',
  TextStamp(:final text) => '$text ${s.terms}',
  IconStamp(:final label) => '$label ${s.terms}',
  FramedStamp(:final text) => '$text ${s.terms}',
  MyStamp(:final name) => name,
}.toLowerCase();

/// Short name of a stamp, for tooltips and screen readers.
String stampLabel(StampDef s) => switch (s) {
  GlyphStamp(:final name) => smuflGlyphs[name]?.description ?? name,
  TextStamp(:final text) => text,
  IconStamp(:final label) => label,
  FramedStamp(:final text) => text,
  MyStamp(:final name) => name,
};

/// The user's own stamps, as palette entries.
List<StampDef> get myStamps => [
  for (final s in CustomStamps.shared.items) s.def,
];

/// Stamps whose words all start a word in [stampSearchText]
/// ("mezzo f" finds mf; "rit" finds rit. and ritenuto): the user's own
/// first, then the catalog's, in order.
List<StampDef> searchStamps(String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+'))
    ..removeWhere((w) => w.isEmpty);
  if (words.isEmpty) return const [];
  final seen = <String>{};
  return [
    for (final s in [...myStamps, for (final c in stampCategories) ...c.stamps])
      if (seen.add(s.id) && _matches(stampSearchText(s), words)) s,
  ];
}

/// The ink a tap with stamp [id] places at [at] (page fractions): one
/// glyph or text item, or a saved stamp's items centred there, all in
/// [color] (unless it was drawn in its own colours) on [layer], at the
/// palette's size and opacity, on a page of [aspect] (width over height).
/// A saved stamp is kept at the palette's default size, so it grows and
/// shrinks with the palette's size as the app's own stamps do.
List<InkItem> stampInk(
  String id,
  Offset at,
  Color color,
  int layer, {
  double aspect = letterAspect,
}) {
  final opacity = StampPrefs.shared.opacity;
  if (id.startsWith(minePrefix)) {
    final mine = CustomStamps.shared.byId(id);
    final saved = mine?.items ?? const <InkItem>[];
    final keep = mine?.keepColours ?? false;
    final grow = StampPrefs.shared.size / StampPrefs.defaultSize;
    return [
      for (final i in inkFromLetter([
        for (final i in saved) i.scaled(grow, Offset.zero),
      ], aspect))
        (keep ? i.moved(at) : i.moved(at).recoloured(color))
            .onLayer(layer)
            .withOpacity(i.opacity * opacity),
    ];
  }
  return [
    InkItem(
      kind: InkKind.stamp,
      layer: layer,
      color: color,
      width: StampPrefs.shared.sizeFor(id),
      opacity: opacity,
      points: [at],
      text: id,
    ),
  ];
}

bool _matches(String text, List<String> words) {
  final parts = text.split(RegExp(r'[\s\-–(),]+'));
  return words.every((w) => parts.any((p) => p.startsWith(w)));
}

/// The stamp with [id] (the user's own or the catalog's), if it's there.
StampDef? stampById(String id) {
  if (id.startsWith(minePrefix)) return CustomStamps.shared.byId(id)?.def;
  for (final c in stampCategories) {
    for (final s in c.stamps) {
      if (s.id == id) return s;
    }
  }
  return null;
}

/// Adds Bravura's licence to the app's licence page.
void registerBravuraLicense() => LicenseRegistry.addLicense(() async* {
  final text = await rootBundle.loadString('assets/fonts/bravura/OFL.txt');
  yield LicenseEntryWithLineBreaks(const ['Bravura'], text);
});
