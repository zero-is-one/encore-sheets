import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'smufl_glyph.dart';
import 'smufl_glyphs.g.dart';
import 'stamp_catalog.dart';

export 'smufl_glyph.dart';
export 'stamp_catalog.dart';

/// The Bravura glyph a placed stamp's text names (`smufl:<name>`), or null
/// for a text stamp (and stamps placed before Bravura: '♭', 'mf').
SmuflGlyph? stampGlyph(String id) => id.startsWith(smuflPrefix)
    ? smuflGlyphs[id.substring(smuflPrefix.length)]
    : null;

/// What search matches a stamp on: its text or SMuFL description, and
/// its extra terms.
String stampSearchText(StampDef s) => switch (s) {
  GlyphStamp(:final name) =>
    '${smuflGlyphs[name]?.description ?? name} ${s.terms}',
  TextStamp(:final text) => '$text ${s.terms}',
}.toLowerCase();

/// Short name of a stamp, for tooltips and screen readers.
String stampLabel(StampDef s) => switch (s) {
  GlyphStamp(:final name) => smuflGlyphs[name]?.description ?? name,
  TextStamp(:final text) => text,
};

/// Stamps whose words all start a word in [stampSearchText]
/// ("mezzo f" finds mf; "rit" finds rit. and ritenuto), in catalog order.
List<StampDef> searchStamps(String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+'))
    ..removeWhere((w) => w.isEmpty);
  if (words.isEmpty) return const [];
  final seen = <String>{};
  return [
    for (final c in stampCategories)
      for (final s in c.stamps)
        if (seen.add(s.id) && _matches(stampSearchText(s), words)) s,
  ];
}

bool _matches(String text, List<String> words) {
  final parts = text.split(RegExp(r'[\s\-–(),]+'));
  return words.every((w) => parts.any((p) => p.startsWith(w)));
}

/// The stamp with [id] in the catalog, if it's there.
StampDef? stampById(String id) {
  for (final c in stampCategories) {
    for (final s in c.stamps) {
      if (s.id == id) return s;
    }
  }
  return null;
}

/// App-wide stamp choices: the size new stamps get, and the ones used
/// lately (newest first), for the palette's Recent tab.
class StampPrefs extends ChangeNotifier {
  StampPrefs._();
  static final shared = StampPrefs._();

  static const minSize = 16.0;
  static const maxSize = 80.0;
  static const defaultSize = 36.0;
  static const _recentMax = 16;

  double size = defaultSize;
  final List<String> recent = [];

  /// Font size of a newly placed stamp: [size] for glyphs (one em is a
  /// staff of four spaces), a bit smaller for text so `rit.` matches.
  double sizeFor(String id) => stampGlyph(id) != null ? size : size * 0.75;

  void setSize(double s) {
    size = s.clamp(minSize, maxSize);
    notifyListeners();
  }

  Map<String, Object?> toJson() => {'size': size, 'recent': recent};

  void fromJson(Map<String, Object?> j) {
    size = ((j['size'] as num?)?.toDouble() ?? defaultSize).clamp(
      minSize,
      maxSize,
    );
    recent
      ..clear()
      ..addAll([
        for (final id in (j['recent'] as List?) ?? const [])
          if (id is String && stampById(id) != null) id,
      ]);
  }

  void used(String id) {
    recent
      ..remove(id)
      ..insert(0, id);
    if (recent.length > _recentMax) recent.removeLast();
    notifyListeners();
  }
}

/// Adds Bravura's licence to the app's licence page.
void registerBravuraLicense() => LicenseRegistry.addLicense(() async* {
  final text = await rootBundle.loadString('assets/fonts/bravura/OFL.txt');
  yield LicenseEntryWithLineBreaks(const ['Bravura'], text);
});
