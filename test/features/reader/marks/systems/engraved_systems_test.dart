import 'dart:math';

import 'package:encore_sheets/features/reader/marks/systems/page_ink.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'engraved_pages.dart';
import 'page_damage.dart';
import 'wrong_rows.dart';

/// Reflow's systems on made-up scores, where every row's place is known:
/// clean, and damaged the way old paper and bad scans are.
void main() {
  setUpAll(pdfrxInitialize);

  const kinds = <String, ScoreKind>{
    'one staff': (
      staves: 1, verses: 0, reach: 6, systemGap: 8, staffGap: 4, //
      space: 1.75, seed: 1,
    ),
    'one staff, tight': (
      staves: 1, verses: 0, reach: 8, systemGap: 1, staffGap: 4, //
      space: 1.6, seed: 2,
    ),
    'one staff, small': (
      staves: 1, verses: 0, reach: 5, systemGap: 4, staffGap: 4, //
      space: 1.2, seed: 3,
    ),
    'a song sheet with three verses': (
      staves: 1, verses: 3, reach: 5, systemGap: 5, staffGap: 4, //
      space: 1.75, seed: 4,
    ),
    'piano': (
      staves: 2, verses: 0, reach: 7, systemGap: 6, staffGap: 6, //
      space: 1.75, seed: 5,
    ),
    'piano, tight': (
      staves: 2, verses: 0, reach: 9, systemGap: 1, staffGap: 3, //
      space: 1.5, seed: 6,
    ),
    'song with piano': (
      staves: 3, verses: 2, reach: 6, systemGap: 4, staffGap: 5, //
      space: 1.6, seed: 7,
    ),
    'quartet': (
      staves: 4, verses: 0, reach: 7, systemGap: 5, staffGap: 5, //
      space: 1.4, seed: 8,
    ),
    'orchestra': (
      staves: 11, verses: 0, reach: 5, systemGap: 5, staffGap: 4, //
      space: 1.1, seed: 9,
    ),
  };

  final pages = <String, List<EngravedPage>>{};
  Future<List<EngravedPage>> pagesOf(String kind) async =>
      pages[kind] ??= await engravedPages(kinds[kind]!);

  String wrong(
    PageGrey page,
    EngravedPage made, [
    double Function(double y)? at,
  ]) => wrongRows(page, [for (final r in made.rows) (r.top, r.bottom)], at);

  for (final kind in kinds.keys) {
    test('clean: $kind', () async {
      for (final (i, p) in (await pagesOf(kind)).indexed) {
        expect(wrong(p.grey, p), '', reason: 'page ${i + 1}');
      }
    });
  }

  for (final MapEntry(key: name, value: damage) in damages.entries) {
    test('damaged: $name', () async {
      final bad = <String>[];
      for (final (k, kind) in kinds.keys.indexed) {
        final page = (await pagesOf(kind)).first;
        for (var seed = 0; seed < 2; seed++) {
          final w = wrong(damage(page.grey, Random(100 * k + seed)), page);
          if (w.isNotEmpty) bad.add('$kind (seed ${100 * k + seed}): $w');
        }
      }
      expect(bad, isEmpty);
    });
  }

  for (final MapEntry(key: name, value: shot) in shots.entries) {
    test(name, () async {
      final bad = <String>[];
      for (final (k, kind) in kinds.keys.indexed) {
        final page = (await pagesOf(kind)).first;
        for (var seed = 0; seed < 3; seed++) {
          final s = shot(page.grey, Random(100 * k + seed));
          final w = wrong(s.picture, page, s.at);
          if (w.isNotEmpty) bad.add('$kind (seed ${100 * k + seed}): $w');
        }
      }
      expect(bad, isEmpty);
    });
  }
}
