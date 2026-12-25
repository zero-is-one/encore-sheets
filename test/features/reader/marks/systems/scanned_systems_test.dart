import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:encore_sheets/features/reader/marks/systems/page_ink.dart';
import 'package:encore_sheets/features/reader/marks/systems/system_finder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'page_damage.dart';
import 'wrong_rows.dart';

/// Reflow's systems on real scans and photos, whose rows were checked by eye
/// (`scans/rows.json`; where they're from: `scans/README.md`).
void main() {
  const folder = 'test/features/reader/marks/systems/scans';
  final json = File('$folder/rows.json').readAsStringSync();
  final scans = {
    for (final MapEntry(:key, :value)
        in (jsonDecode(json) as Map<String, dynamic>).entries)
      key: [
        for (final [top, bottom] in (value as List).cast<List<dynamic>>())
          ((top as num).toDouble(), (bottom as num).toDouble()),
      ],
  };

  PageGrey read(String name) {
    final jpg = img.decodeJpg(File('$folder/$name.jpg').readAsBytesSync())!;
    return PageGrey(
      jpg.width,
      jpg.height,
      Uint8List.fromList([for (final p in jpg) p.r.toInt()]),
    );
  }

  for (final MapEntry(key: name, value: rows) in scans.entries) {
    test('scan: $name', () {
      final page = read(name);
      rows.isEmpty
          ? expect(findSystems(page), isNull, reason: 'has no staves')
          : expect(wrongRows(page, rows), '');
    });
  }

  test('scans up to 3 degrees crooked', () {
    const names = ['sonata_dense', 'lied', 'violin_studies', 'cello_part'];
    for (final name in names) {
      for (final degrees in [-3.0, 3.0]) {
        expect(
          findSystems(turned(read(name), degrees)),
          hasLength(scans[name]!.length),
          reason: '$name, $degrees',
        );
      }
    }
  });

  test('a very crooked page is no error', () {
    // One row's low end is lower than the next one's high end.
    for (final name in ['organ', 'sonata_ossias', 'old_book_on_scanner']) {
      for (final degrees in [-5.0, -4.0, 4.0, 5.0]) {
        findSystems(turned(read(name), degrees));
      }
    }
  });

  // Good scans, put in front of a background. Only those with larger staves:
  // the scans are kept at 1000 pixels, and taking a picture of that loses
  // detail that a real photo, made smaller only afterwards, still has.
  const good = [
    'sonata_ossias',
    'lied',
    'violin_studies',
    'organ',
    'cello_part',
  ];
  for (final MapEntry(key: how, value: shot) in shots.entries) {
    test('scans $how', () {
      final bad = <String>[];
      for (final (k, name) in good.indexed) {
        for (var seed = 10 * k; seed < 10 * k + 2; seed++) {
          final s = shot(read(name), Random(seed));
          final w = wrongRows(s.picture, scans[name]!, s.at);
          if (w.isNotEmpty) bad.add('$name (seed $seed): $w');
        }
      }
      expect(bad, isEmpty);
    });
  }
}
