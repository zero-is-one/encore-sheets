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

  test('every cue stamp has its icon, and framed ids read back', () {
    for (final c in stampCategories) {
      for (final s in c.stamps) {
        if (s is IconStamp) expect(stampIcon(s.id), isNotNull, reason: s.id);
        if (s is FramedStamp) {
          expect(framedStamp(s.id), (frame: s.frame, text: s.text));
        }
      }
    }
    expect(framedStamp('box:A'), (frame: StampFrame.box, text: 'A'));
    expect(framedStamp('smufl:coda'), isNull);
    expect(framedStamp('box:'), isNull);
    expect(framedStamp('rit.'), isNull);
    expect(stampIcon('icon:nothing'), isNull);
  });

  test('glyph, cue and framed stamps are boxed around their point', () {
    for (final id in ['icon:eyeglass', 'box:A', 'circle:2', 'ending:1.']) {
      final e = stampExtent(id, 20)!;
      expect(e.width, greaterThan(0), reason: id);
      expect(e.height, greaterThan(0), reason: id);
      final item = InkItem(
        kind: InkKind.stamp,
        layer: 0,
        color: const Color(0xFF000000),
        width: 20,
        points: const [Offset(0.5, 0.5)],
        text: id,
      );
      expect(item.bounds.center.dx, closeTo(0.5, 1e-9), reason: id);
    }
    expect(stampExtent('rit.', 20), isNull);
    expect(
      stampExtent('circle:1', 20)!.width,
      stampExtent('circle:1', 20)!.height,
    );
  });

  test('search finds cues, rehearsal letters and string numbers', () {
    List<String> ids(String q) => [for (final s in searchStamps(q)) s.id];
    expect(ids('glasses'), ['icon:eyeglass']);
    expect(ids('watch'), contains('icon:eyeglass'));
    expect(ids('rehearsal'), contains('box:C'));
    expect(ids('string'), contains('circle:3'));
    expect(ids('volta'), contains('ending:2.'));
  });

  test('stamp prefs keep favourites, colour and the folded palette', () {
    final p = StampPrefs.shared
      ..fromJson(const {})
      ..toggleFavourite('smufl:coda')
      ..toggleFavourite('icon:eyeglass')
      ..used('rit.')
      ..used('smufl:coda')
      ..setColor(const Color(0xFFDC2626))
      ..setCompact(true);
    expect(p.favourites, ['smufl:coda', 'icon:eyeglass']);
    expect(p.quick, ['smufl:coda', 'icon:eyeglass', 'rit.']);

    final json = p.toJson();
    p.fromJson(const {});
    expect(p.favourites, isEmpty);
    expect(p.color, isNull);
    expect(p.compact, isFalse);
    p.fromJson(const {
      'favourites': ['smufl:coda', 'gone', 3],
    });
    expect(p.favourites, ['smufl:coda']);
    p.fromJson(json);
    expect(p.favourites, ['smufl:coda', 'icon:eyeglass']);
    expect(p.color, const Color(0xFFDC2626));
    expect(p.compact, isTrue);

    p
      ..toggleFavourite('smufl:coda')
      ..forget('rit.');
    expect(p.favourites, ['icon:eyeglass']);
    expect(p.recent, ['smufl:coda']);
    p.fromJson(const {});
  });

  test('new stamps are sized to sit at about the same height', () {
    StampPrefs.shared.fromJson(const {'size': 40});
    expect(StampPrefs.shared.sizeFor('smufl:coda'), 40);
    expect(StampPrefs.shared.sizeFor('icon:eye'), 28);
    expect(StampPrefs.shared.sizeFor('box:A'), 20);
    expect(StampPrefs.shared.sizeFor('rit.'), 30);
    StampPrefs.shared.fromJson(const {});
  });
}
