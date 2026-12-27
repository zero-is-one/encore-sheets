import 'package:encore_sheets/core/values/look_alikes.dart';
import 'package:flutter_test/flutter_test.dart';

List<List<String>> _names(
  Map<String, int> counts, {
  bool Function(String, String)? apart,
}) => [
  for (final g in findLookAlikes(counts, names: true, apart: apart)) g.values,
];

List<Set<String>> _words(List<String> values) => [
  for (final g in findLookAlikes({for (final v in values) v: 1}, names: false))
    g.values.toSet(),
];

void main() {
  test('initials and a bare surname go with the full name', () {
    final found = findLookAlikes({
      'J.S. Bach': 12,
      'Bach': 4,
      'Johann Sebastian Bach': 2,
      'JS Bach': 1,
      'Joh. Seb. Bach': 1,
      'C.P.E. Bach': 3,
    }, names: true);
    expect(found, hasLength(1));
    expect(found.single.values.first, 'Johann Sebastian Bach');
    expect(found.single.values.toSet(), {
      'Johann Sebastian Bach',
      'J.S. Bach',
      'JS Bach',
      'Joh. Seb. Bach',
      'Bach',
    });
    expect(found.single.sameSurname, isTrue);
    expect(found.single.others, ['C.P.E. Bach']);
  });

  test('a surname spelled in several ways', () {
    expect(
      _names({'Tchaikovsky': 5, 'Tschaikowsky': 1, 'P. I. Tchaikovsky': 2}),
      [
        ['P. I. Tchaikovsky', 'Tchaikovsky', 'Tschaikowsky'],
      ],
    );
    expect(_names({'Rachmaninov': 1, 'Rachmaninoff': 3}), [
      ['Rachmaninoff', 'Rachmaninov'],
    ]);
    expect(_names({'Dvořák': 1, 'Antonin Dvorak': 3}), hasLength(1));
    expect(_names({'L. v. Beethoven': 1, 'Ludwig van Beethoven': 3}), [
      ['Ludwig van Beethoven', 'L. v. Beethoven'],
    ]);
    expect(_names({'C. Saint-Saëns': 1, 'Camille Saint-Saens': 1}), [
      ['Camille Saint-Saens', 'C. Saint-Saëns'],
    ]);
  });

  test('other people of one surname are left alone', () {
    expect(_names({'Robert Schumann': 3, 'Clara Schumann': 2}), isEmpty);
    expect(_names({'Johann Strauss I': 1, 'Johann Strauss II': 2}), isEmpty);
    expect(_names({'J.S. Bach': 1, 'J.C. Bach': 1}), isEmpty);
    expect(_names({'John Williams': 1, 'Ralph Vaughan Williams': 1}), isEmpty);
    expect(_names({'Frank Martin': 1, 'Martini': 1}), isEmpty);
    expect(_names({'Lennon/McCartney': 1, 'Paul McCartney': 1}), isEmpty);
    expect(_names({'Haydn': 1, 'Handel': 1, 'Holst': 1}), isEmpty);
  });

  test('a surname that fits two people says so', () {
    final g = findLookAlikes({
      'Robert Schumann': 3,
      'Clara Schumann': 2,
      'Schumann': 2,
    }, names: true).single;
    expect(g.values, ['Robert Schumann', 'Schumann']);
    expect(g.others, ['Clara Schumann']);
  });

  test('values marked as not the same are never put together', () {
    bool apart(String a, String b) => {a, b}.containsAll({'Bach', 'J.S. Bach'});
    expect(_names({'J.S. Bach': 2, 'Bach': 1}, apart: apart), isEmpty);
    expect(
      _names({
        'Johann Sebastian Bach': 1,
        'J.S. Bach': 2,
        'Bach': 1,
      }, apart: apart),
      [
        ['Johann Sebastian Bach', 'J.S. Bach'],
      ],
    );
  });

  test('genres and tags: case, spaces, plurals, near spellings', () {
    expect(_words(['Recital', 'recital', 'Recitals']), [
      {'Recital', 'recital', 'Recitals'},
    ]);
    expect(
      _words(['Film music', 'film-music', 'Filmmusic']).single,
      hasLength(3),
    );
    expect(_words(['Baroque', 'Barock']), hasLength(1));
    expect(_words(['Romantic', 'Romantik']), hasLength(1));
    expect(_words(['Étude', 'Etudes']), hasLength(1));
    expect(_words(['Lullaby', 'Lullabies']), hasLength(1));
  });

  test('genres and tags that differ in what matters are left alone', () {
    expect(_words(['Grade 1', 'Grade 2', 'Grade 10']), isEmpty);
    expect(_words(['Violin I', 'Violin II']), isEmpty);
    expect(_words(['Rock', 'Folk', 'Funk', 'Pop', 'Bop']), isEmpty);
    expect(_words(['Classical', 'Classic rock', 'Jazz']), isEmpty);
    expect(_words(['Major', 'Minor']), isEmpty);
  });

  test('thousands of names are quick to go through', () {
    const a = ['Ba', 'Ro', 'Ti', 'Mu', 'Ze', 'Ka', 'Do', 'Vi', 'Lo', 'Che'];
    final counts = {
      for (final x in a)
        for (final y in a)
          for (final z in a)
            for (final n in ['Anna', 'Bela', 'C.', 'D.', 'Emil'])
              '$n $x${y.toLowerCase()}${z.toLowerCase()}rin': 1,
    };
    final clock = Stopwatch()..start();
    findLookAlikes(counts, names: true);
    // Under 100 ms in a release build; tests run unoptimized, and beside
    // others on a busy machine.
    expect(counts, hasLength(5000));
    expect(clock.elapsed, lessThan(const Duration(seconds: 10)));
  });
}
