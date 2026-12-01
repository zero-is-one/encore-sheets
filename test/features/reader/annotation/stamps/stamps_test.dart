import 'dart:ui';

import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/smufl_glyphs.g.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every glyph stamp is in the generated Bravura table', () {
    for (final c in stampCategories) {
      for (final s in c.stamps) {
        if (s is GlyphStamp) {
          expect(smuflGlyphs[s.name], isNotNull, reason: s.name);
        }
      }
    }
  });

  test('ids are unique within a tab, and every tab has stamps', () {
    for (final c in stampCategories) {
      final ids = [for (final s in c.stamps) s.id];
      expect(ids.toSet().length, ids.length, reason: c.name);
      expect(ids, isNotEmpty);
    }
  });

  test('search matches descriptions, extra terms and word starts', () {
    List<String> ids(String q) => [for (final s in searchStamps(q)) s.id];
    expect(ids('mf'), contains('smufl:dynamicMF'));
    expect(ids('mezzo f'), ['smufl:dynamicMF']);
    expect(ids('rit'), contains('rit.'));
    expect(ids('fermata'), contains('smufl:fermataLongAbove'));
    expect(ids('doit'), contains('smufl:brassDoitShort'));
    expect(ids('MAJ7'), ['smufl:csymMajorSeventh']);
    expect(ids('zzz'), isEmpty);
    expect(ids('   '), isEmpty);
  });

  test('glyph ids resolve; text and old stamps do not', () {
    expect(stampGlyph('smufl:accidentalFlat')?.codepoint, 0xE260);
    expect(stampGlyph('smufl:notAGlyph'), isNull);
    expect(stampGlyph('rit.'), isNull);
    expect(stampGlyph('♭'), isNull);
  });

  test('a Bravura stamp is boxed around its point', () {
    const at = Offset(0.5, 0.5);
    const item = InkItem(
      kind: InkKind.stamp,
      layer: 0,
      color: Color(0xFF000000),
      width: 36,
      points: [at],
      text: 'smufl:dynamicMF',
    );
    final b = item.bounds;
    expect(b.center.dx, closeTo(at.dx, 1e-9));
    expect(b.center.dy, closeTo(at.dy, 1e-9));
    expect(b.width, greaterThan(0.01));
    expect(b.width, lessThan(0.05));
  });

  test('stamp prefs keep size and recent stamps, and drop unknown ones', () {
    final p = StampPrefs.shared
      ..setSize(500)
      ..used('rit.')
      ..used('smufl:dynamicMF')
      ..used('rit.');
    expect(p.size, StampPrefs.maxSize);
    expect(p.recent.take(2), ['rit.', 'smufl:dynamicMF']);

    p.fromJson({
      'size': 20,
      'recent': ['smufl:coda', 'gone', 3],
    });
    expect(p.size, 20);
    expect(p.recent, ['smufl:coda']);
    expect(p.sizeFor('smufl:coda'), 20);
    expect(p.sizeFor('rit.'), 15);
  });
}
