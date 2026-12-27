import 'dart:ui';

import 'package:encore_sheets/core/text_reader/text_word.dart';
import 'package:encore_sheets/features/import/naming/title_finder.dart';
import 'package:flutter_test/flutter_test.dart';

/// [text] printed in letters [size] page widths tall, starting at [x], [y].
List<TextWord> printed(String text, double x, double y, double size) {
  final words = <TextWord>[];
  for (final w in text.split(' ')) {
    final width = w.length * size * 0.5;
    words.add(TextWord(w, Rect.fromLTWH(x, y, width, size)));
    x += width + size * 0.4;
  }
  return words;
}

void main() {
  PrintedNames find(List<TextWord> words, {double? music = 0.4}) =>
      findNames(words, height: 1.4, musicTop: music, staffSpace: 0.007);

  test('the largest print above the music is the title, a name at the right '
      'the composer', () {
    expect(
      find([
        ...printed('Swing', 0.08, 0.3, 0.02),
        ...printed('Autumn Leaves', 0.35, 0.1, 0.04),
        ...printed('Joseph Kosma', 0.78, 0.2, 0.018),
        ...printed('And all the lyrics', 0.1, 0.7, 0.05),
      ]),
      (title: 'Autumn Leaves', composer: 'Joseph Kosma'),
    );
  });

  test('a title over two lines, in capitals', () {
    expect(
      find([
        ...printed('DANCE OF THE', 0.36, 0.08, 0.04),
        ...printed('SUGAR PLUM FAIRY', 0.32, 0.13, 0.04),
        ...printed('P. I. TCHAIKOVSKY (1840-1893)', 0.7, 0.22, 0.016),
      ]),
      (title: 'Dance Of The Sugar Plum Fairy', composer: 'P. I. Tchaikovsky'),
    );
  });

  test('who it says it is by, but not the arranger', () {
    expect(
      find([
        ...printed('Misty', 0.45, 0.1, 0.04),
        ...printed('Arr. Jane Doe', 0.78, 0.2, 0.018),
        ...printed('Music by Erroll Garner', 0.1, 0.2, 0.018),
      ]).composer,
      'Erroll Garner',
    );
  });

  test('tempos, parts and small print name nothing', () {
    expect(
      find([
        ...printed('Violoncello', 0.4, 0.1, 0.04),
        ...printed('Allegro moderato', 0.08, 0.2, 0.03),
        ...printed('con anima', 0.1, 0.35, 0.014),
        ...printed('VII.', 0.5, 0.05, 0.04),
        ...printed('Op. 86', 0.8, 0.3, 0.02),
      ]),
      noNames,
    );
  });

  test('titles that begin as a credit, a number or a tempo does', () {
    for (final title in [
      'No Woman No Cry', 'Music Box Dancer', 'Fast Car', '1999', 'Swing Low', //
      'By the Rivers of Babylon', 'From a Distance', 'Adagio for Strings',
      'Words Get in the Way', '春雨',
    ]) {
      expect(
        find([
          ...printed(title, 0.3, 0.1, 0.045),
          ...printed('A Song of Love', 0.38, 0.18, 0.025),
          ...printed('Tracy Chapman', 0.76, 0.22, 0.018),
        ]),
        (title: title, composer: 'Tracy Chapman'),
        reason: title,
      );
    }
  });

  test('credits, numbers and tempos are still no titles', () {
    for (final line in [
      'No. 5 in C minor', 'No 5', 'No. IV', 'Music by Erroll Garner', //
      'Words and Music by Paul Simon', 'Music and Lyrics', 'Music: Paul Simon',
      'By Bob Marley', 'From the film Titanic', 'From "Cats"', 'Fast swing',
      'Medium rock', 'Slowly, with feeling', 'Adagio', 'Andante cantabile',
    ]) {
      expect(find(printed(line, 0.3, 0.1, 0.045)).title, '', reason: line);
    }
    expect(
      find([
        ...printed('Perfect', 0.4, 0.1, 0.045),
        ...printed('By the Rivers', 0.36, 0.15, 0.04),
      ]).title,
      'Perfect',
    );
  });

  test('a composer called Ed, but no editor', () {
    String composer(String credit) => find([
      ...printed('Perfect', 0.4, 0.1, 0.04),
      ...printed(credit, 0.72, 0.2, 0.018),
    ]).composer;
    expect(composer('Ed Sheeran'), 'Ed Sheeran');
    expect(composer('Words and Music by Ed Sheeran'), 'Ed Sheeran');
    expect(composer('Ed. Jane Doe'), '');
    expect(composer('Jane Doe, ed.'), '');
  });

  test('what the reader only guessed is left out', () {
    expect(
      find([
        for (final w in printed('Nivace', 0.4, 0.1, 0.04))
          TextWord(w.text, w.box, sure: 30),
      ]),
      noNames,
    );
  });

  test('a file name that says nothing', () {
    for (final name in [
      'scan_0042', 'Scan0042', 'IMG-20260112-WA0003', 'Document (3)', //
      '20260112', 'IMG_4711', 'Untitled', 'Adobe Scan 12 Jan 2026',
      '3f2b8c1e-aaaa-bbbb-cccc-1234567890ab', 'CamScanner 12-01-2026 10.15',
    ]) {
      expect(isEmptyName(name), isTrue, reason: name);
    }
    for (final name in [
      'Misty', 'clair_de_lune - debussy', 'Page of Swords', 'Opus 23', //
      'IMSLP01234-Chopin', 'Scan Misty',
    ]) {
      expect(isEmptyName(name), isFalse, reason: name);
    }
  });
}
