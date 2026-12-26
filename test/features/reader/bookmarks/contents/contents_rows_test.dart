import 'dart:typed_data';

import 'dart:ui';

import 'package:encore_sheets/core/text_reader/text_word.dart';
import 'package:encore_sheets/features/reader/bookmarks/contents/contents_rows.dart';
import 'package:encore_sheets/features/reader/bookmarks/contents/dot_leaders.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = 0.02;

/// [text] on line [line] from [x], on a page tilted by [tilt].
List<TextWord> at(double x, int line, String text, {double tilt = 0}) {
  final words = <TextWord>[];
  for (final w in text.split(' ')) {
    final width = w.length * _size * 0.5;
    final y = 0.1 + line * 0.037 + tilt * (x + width / 2);
    words.add(TextWord(w, Rect.fromLTWH(x, y, width, _size)));
    x += width + _size * 0.4;
  }
  return words;
}

void main() {
  const titles = ['All of Me', 'Blue Bossa', 'Sonata 14 in C', 'Misty'];
  const pages = ['4', '9', '14', '101'];

  test('titles, then page numbers across a wide gap, on a tilted page', () {
    for (final tilt in [0.0, 0.012, -0.012]) {
      final rows = contentsRows([
        ...at(0.4, -1, 'Contents', tilt: tilt),
        for (final (i, t) in titles.indexed) ...[
          ...at(0.1, i, t, tilt: tilt),
          ...at(0.88, i, pages[i], tilt: tilt),
        ],
      ]);
      expect(rows, [
        for (final (i, t) in titles.indexed) [t, pages[i]],
      ], reason: '$tilt');
    }
  });

  test('page numbers first, and a column of composers', () {
    expect(
      contentsRows([
        for (final (i, t) in titles.indexed) ...at(0.1, i, '${pages[i]} $t'),
      ]),
      [
        for (final (i, t) in titles.indexed) [t, pages[i]],
      ],
    );
    expect(
      contentsRows([
        for (final (i, t) in titles.indexed) ...[
          ...at(0.1, i, t),
          ...at(0.5, i, 'Jane Doe'),
          ...at(0.88, i, pages[i]),
        ],
      ]),
      [
        for (final (i, t) in titles.indexed) [t, pages[i], 'Jane Doe'],
      ],
    );
  });

  test('two columns read one after the other', () {
    expect(
      contentsRows([
        for (var i = 0; i < 2; i++) ...[
          ...at(0.08, i, titles[i]),
          ...at(0.4, i, pages[i]),
          ...at(0.55, i, titles[i + 2]),
          ...at(0.9, i, pages[i + 2]),
        ],
      ]),
      [
        for (final (i, t) in titles.indexed) [t, pages[i]],
      ],
    );
  });

  test('dots, numbered lists, look-alike digits and long titles', () {
    expect(
      contentsRows([
        ...at(0.1, 0, '1. Misty......4'),
        ...at(0.1, 1, '2. Caravan ..... l2'),
        ...at(0.1, 2, 'A Very Long Title That'),
        ...at(0.16, 3, 'Goes On . . . . . 23'),
      ]),
      [
        ['Misty', '4'],
        ['Caravan', '12'],
        ['A Very Long Title That Goes On', '23'],
      ],
    );
    expect(contentsRows(const []), isEmpty);
  });

  test('rows of dots are erased, letters and three dots stay', () {
    const w = 600, h = 200;
    final page = Uint8List(w * h)..fillRange(0, w * h, 240);
    void block(int x, int y, int size) {
      for (var j = 0; j < size; j++) {
        page.fillRange((y + j) * w + x, (y + j) * w + x + size, 0);
      }
    }

    block(20, 50, 14); // a letter
    for (var x = 60; x < 500; x += 12) {
      block(x, 61, 3);
    }
    for (var x = 60; x < 96; x += 12) {
      block(x, 141, 3);
    }
    final out = eraseDotLeaders(page, w, h);
    int ink(int y) =>
        [for (var x = 0; x < w; x++) out[y * w + x]]
            .where((v) => v < 60)
            .length;
    expect(ink(62), 14, reason: 'only the letter is left');
    expect(ink(142), 9);
  });
}
