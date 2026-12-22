import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/values/value_match.dart';
import 'package:encore_sheets/core/values/value_vocab.dart';
import 'package:encore_sheets/core/values/values_edit.dart';
import 'package:flutter_test/flutter_test.dart';

const _composers = {
  'Bach': 22,
  'Chopin': 14,
  'Schubert': 7,
  'Schumann': 6,
  'Clara Schumann': 2,
  'Rachmaninoff': 5,
  'Fauré': 3,
};

void main() {
  group('matching', () {
    test('folding ignores case and accents', () {
      expect(foldValue('  Fauré '), 'faure');
      expect(foldValue('Dvořák'), 'dvorak');
      expect(sameValue('Recital', 'recital'), isTrue);
      expect(sameValue('Gymnopédie', 'GYMNOPEDIE'), isTrue);
    });

    test('starts-with first (word starts too), then by use', () {
      expect(
        [for (final m in matchValues(_composers, 'sch')) m.value],
        ['Schubert', 'Schumann', 'Clara Schumann'],
      );
      expect(
        [for (final m in matchValues(_composers, 'faure')) m.value],
        ['Fauré'],
      );
    });

    test('empty query gives the most used, minus the picked ones', () {
      final top = matchValues(_composers, '', picked: ['bach'], max: 2);
      expect([for (final m in top) m.value], ['Chopin', 'Schubert']);
      expect(top.first.count, 14);
    });

    test('the library spelling of a typed value', () {
      expect(vocabSpelling(_composers, 'chopin'), 'Chopin');
      expect(vocabSpelling(_composers, 'faure'), 'Fauré');
      expect(vocabSpelling(_composers, 'Debussy'), isNull);
    });

    test('a near spelling, but not of short or exact values', () {
      expect(nearValue(_composers, 'Rachmaninov'), 'Rachmaninoff');
      expect(nearValue(_composers, 'Schuman'), 'Schumann');
      expect(nearValue(_composers, 'chopin'), isNull);
      expect(nearValue(_composers, 'Bch'), isNull);
      expect(nearValue(_composers, 'Debussy'), isNull);
      expect(editDistance('kitten', 'sitting'), 3);
    });
  });

  group('editing values of several scores', () {
    test('of very many, the first show, and those all scores have', () {
      final counts = {for (var i = 0; i < 9; i++) 'v$i': i == 7 ? 5 : 1};
      expect(
        [for (final e in shownValues(counts, 5, 3)) e.key],
        ['v0', 'v1', 'v2', 'v7'],
      );
    });

    test('counts values across scores, case-insensitively', () {
      expect(
        countValues([
          ['Recital', 'Grade 3'],
          ['recital'],
        ]),
        {'Recital': 2, 'Grade 3': 1},
      );
    });

    test('a change adds to all and takes off all, leaving the rest', () {
      final before = {'Recital': 2, 'Grade 3': 1, 'Old': 1};
      var after = withValue(before, 'Encore', 2);
      after = withValue(after, 'grade 3', 2);
      after = withoutValue(after, 'Old');
      final c = valuesChange(before, after, 2);
      expect(c.added, ['Grade 3', 'Encore']);
      expect(c.removed, ['Old']);
      expect(applyValuesChange(['Recital', 'Old'], c), [
        'Recital',
        'Grade 3',
        'Encore',
      ]);
      expect(applyValuesChange(['Recital', 'Grade 3'], c), [
        'Recital',
        'Grade 3',
        'Encore',
      ]);
      expect(isNoChange(valuesChange(before, before, 2)), isTrue);
    });

    test('a value taken off and added in another spelling stays', () {
      const change = (added: ['Fauré'], removed: ['Faure']);
      expect(applyValuesChange(['Faure', 'Ravel'], change), ['Ravel', 'Fauré']);
      expect(applyValuesChange(['Ravel'], change), ['Ravel', 'Fauré']);
    });

    test('single keeps one value', () {
      expect(withValue({'C major': 1}, 'D minor', 1, single: true), {
        'D minor': 1,
      });
    });
  });

  group('vocabulary and hints', () {
    final scores = [
      const Score(
        id: 1,
        title: 'Nocturne Op. 9',
        composer: 'Chopin',
        era: 'Romantic',
        tags: ['nocturne', 'recital'],
      ),
      const Score(
        id: 2,
        title: 'Waltz',
        composer: 'chopin',
        era: 'Romantic',
        tags: ['recital'],
      ),
      const Score(
        id: 3,
        title: 'Mazurka',
        composer: 'Chopin',
        era: 'Romantic, Folk',
      ),
      const Score(id: 4, title: 'Prelude', composer: 'Bach', era: 'Baroque'),
    ];

    test('counts each value once per score, spelled as most do', () {
      expect(valueVocab(scores, ValueKind.composers.of), {
        'Chopin': 3,
        'Bach': 1,
      });
      expect(valueVocab(scores, ValueKind.genres.of)['Romantic'], 3);
    });

    test('suggests values named in the title or file name', () {
      final vocab = valueVocab(scores, ValueKind.composers.of);
      final hints = valueHints(
        kind: ValueKind.composers,
        vocab: vocab,
        scores: scores,
        name: 'Nocturne in E flat chopin_op9_no2.pdf',
      );
      expect([for (final h in hints) h.value], ['Chopin']);
      expect(hints.single.composer, isNull);
    });

    test('suggests what most other scores by the composer share', () {
      final vocab = valueVocab(scores, ValueKind.genres.of);
      final hints = valueHints(
        kind: ValueKind.genres,
        vocab: vocab,
        scores: scores,
        composers: ['Chopin'],
      );
      expect(hints, [
        (value: 'Romantic', composer: 'Chopin', shared: 3, of: 3),
      ]);
      // Not what the score already has, nor from the score itself.
      expect(
        valueHints(
          kind: ValueKind.genres,
          vocab: vocab,
          scores: scores,
          composers: ['Chopin'],
          picked: ['romantic'],
        ),
        isEmpty,
      );
      final tags = valueHints(
        kind: ValueKind.tags,
        vocab: valueVocab(scores, ValueKind.tags.of),
        scores: scores,
        composers: ['Chopin'],
        exceptId: 3,
      );
      expect([for (final h in tags) h.value], ['recital']);
    });
  });

  test('accents kept as characters of their own are set aside', () {
    expect(foldValue('Dvor\u030ca\u0301k'), 'dvorak');
    expect(foldValue('Dvořák'), 'dvorak');
    expect(foldValue('Învățător'), 'invatator');
    // Another letter in Cyrillic, not an accent.
    expect(foldValue('и\u0306'), 'и\u0306');
  });
}
