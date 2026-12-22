import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/features/reader/browse/browse_models.dart';
import 'package:encore_sheets/features/reader/browse/index_collation.dart';
import 'package:encore_sheets/features/reader/browse/score_sort.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => indexLanguageOverride = null);

  List<String> sorted(List<String> titles) => [...titles]..sort(compareIndexed);

  test('more Latin letters file under their base letter', () {
    indexLanguageOverride = 'en';
    expect(indexLetter('Łódź'), 'L');
    expect(indexLetter('Řecké tance'), 'R');
    expect(indexLetter('Ægir'), 'A');
    expect(sortKey('Straße'), 'strasse');
  });

  test('Swedish sorts å ä ö after z; Danish æ ø å', () {
    indexLanguageOverride = 'sv';
    expect(sorted(['Öde', 'Zigenarliv', 'Ändå', 'Åkersång', 'Alla']), [
      'Alla',
      'Zigenarliv',
      'Åkersång',
      'Ändå',
      'Öde',
    ]);
    expect(indexLetter('Åkersång'), 'Å');
    expect(railLetters(const []).sublist(26), ['Z', 'Å', 'Ä', 'Ö']);

    indexLanguageOverride = 'da';
    expect(sorted(['Åen', 'Østerled', 'Ærø']), ['Ærø', 'Østerled', 'Åen']);

    // Elsewhere å is an a.
    indexLanguageOverride = 'de';
    expect(indexLetter('Åkersång'), 'A');
  });

  test('Cyrillic files under its own letters, in alphabet order', () {
    indexLanguageOverride = 'uk';
    expect(indexLetter('Ґалицький танець'), 'Ґ');
    expect(sorted(['Дума', 'Ґалицький', 'Гопак']), [
      'Гопак',
      'Ґалицький',
      'Дума',
    ]);
    indexLanguageOverride = 'ru';
    expect(indexLetter('Ёлочка'), 'Е');
  });

  test('Greek, Hebrew and Arabic set accents and marks aside', () {
    indexLanguageOverride = 'en';
    expect(indexLetter('Ύμνος'), 'Υ');
    expect(indexLetter('שִׁיר'), 'ש');
    expect(indexLetter('أغنية'), 'ا');
  });

  test('kana file by row, Hangul by first consonant, Han together', () {
    indexLanguageOverride = 'ja';
    expect(indexLetter('さくら'), 'さ');
    expect(indexLetter('サクラ'), 'さ');
    expect(indexLetter('ぎんが'), 'か');
    expect(indexLetter('荒城の月'), '漢');
    indexLanguageOverride = 'ko';
    expect(indexLetter('아리랑'), 'ㅇ');
    expect(indexLetter('꽃'), 'ㄱ');
    indexLanguageOverride = 'zh';
    expect(indexLetter('茉莉花'), '汉');
  });

  test("the app language's alphabet comes first on the rail", () {
    indexLanguageOverride = 'ru';
    final rail = railLetters(const ['Ω']);
    expect(rail.first, '#');
    expect(rail[1], 'А');
    expect(rail.indexOf('A'), greaterThan(rail.indexOf('Я')));
    expect(rail.last, 'Ω');
    expect(sorted(['Allegro', 'Калинка', '3 вальса']), [
      '3 вальса',
      'Калинка',
      'Allegro',
    ]);
  });

  test('an English rail is # and A to Z', () {
    indexLanguageOverride = 'en';
    expect(railLetters(const []), [
      '#',
      for (var c = 0x41; c <= 0x5A; c++) String.fromCharCode(c),
    ]);
  });

  test('scores sort by the new language once it changes', () {
    List<String> sorted() {
      final list = [
        for (final (i, t) in ['Åse', 'Zebra', 'Azure'].indexed)
          Score(id: i, title: t),
      ];
      sortScores(list, ScoreSort.title);
      return [for (final s in list) s.title];
    }

    indexLanguageOverride = 'en';
    expect(sorted(), ['Åse', 'Azure', 'Zebra']);
    indexLanguageOverride = 'sv';
    expect(sorted(), ['Azure', 'Zebra', 'Åse']);
  });
}
