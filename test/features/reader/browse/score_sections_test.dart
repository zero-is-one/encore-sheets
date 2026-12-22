import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/browse_models.dart';
import 'package:encore_sheets/features/reader/browse/score_filter.dart';
import 'package:encore_sheets/features/reader/browse/score_sections.dart';
import 'package:encore_sheets/features/reader/browse/score_sort.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('indexLetter files accents under their letter, the rest under #', () {
    expect(indexLetter('Für Elise'), 'F');
    expect(indexLetter('étude'), 'E');
    expect(indexLetter('3 Scales'), '#');
    expect(indexLetter('¡Olé!'), '#');
    expect(indexLetter(''), '#');
  });

  test('compareIndexed ignores case and puts # first', () {
    final titles = ['bolero', 'Allegro', '3 Scales', 'Étude']
      ..sort(compareIndexed);
    expect(titles, ['3 Scales', 'Allegro', 'bolero', 'Étude']);
  });

  test('search finds every word, in any order', () {
    List<int> ids(String q) => [
      for (final s in filterScores(query: q, sort: ScoreSort.title)) s.id,
    ];
    expect(ids('bach prelude'), [2]);
    expect(ids('  PRELUDE   Bach '), [2]);
    expect(ids('bach prelude minuet'), isEmpty);
  });

  test('title sort makes one section per letter, in order', () {
    final sections = scoreSections(
      filterScores(query: '', sort: ScoreSort.title),
      ScoreSort.title,
    )!;
    final labels = [for (final s in sections) s.label];
    expect(labels, [...labels.toSet()]);
    expect(labels.first, 'A');
    expect(sections.expand((s) => s.scores), hasLength(sampleScores.length));
  });

  test('composer sort groups by composer, filed by surname', () {
    final sections = scoreSections(
      filterScores(query: '', sort: ScoreSort.composer),
      ScoreSort.composer,
    )!;
    final bach = sections.firstWhere((s) => s.label == 'J. S. Bach');
    expect(bach.letter, 'B');
    expect(bach.scores, hasLength(3));
    final beethoven = sections.firstWhere(
      (s) => s.label == 'Ludwig van Beethoven',
    );
    expect(beethoven.letter, 'B');
    expect(sections.where((s) => s.label == 'J. S. Bach'), hasLength(1));
  });

  test('a composer spelled with and without accents is one section', () {
    final scores = [
      const Score(id: 1, title: 'Cello Concerto', composer: 'Antonín Dvořák'),
      const Score(id: 2, title: 'Humoresque', composer: 'Antonin Dvorak'),
      const Score(id: 3, title: 'Rusalka', composer: 'Antonín Dvořák'),
      const Score(id: 4, title: 'La Mer', composer: 'Claude Debussy'),
    ];
    sortScores(scores, ScoreSort.composer);
    final sections = scoreSections(scores, ScoreSort.composer)!;
    expect(
      [for (final s in sections) (s.label, s.scores.length)],
      [('Claude Debussy', 1), ('Antonín Dvořák', 3)],
    );
  });

  test('only title and composer sorts have an index', () {
    for (final sort in ScoreSort.values) {
      final sections = scoreSections(sampleScores, sort);
      final indexed = sort == ScoreSort.title || sort == ScoreSort.composer;
      expect(sections == null, !indexed, reason: '$sort');
    }
  });

  test('a letter without scores jumps to the next one, or the last', () {
    final sections = [
      for (final l in ['A', 'C', 'M'])
        ScoreSection(label: l, letter: l, scores: []),
    ];
    expect(sectionForLetter(sections, '#'), 0);
    expect(sectionForLetter(sections, 'B'), 1);
    expect(sectionForLetter(sections, 'M'), 2);
    expect(sectionForLetter(sections, 'Z'), 2);

    // Z to A: the first section at or before the letter.
    final down = sections.reversed.toList();
    expect(sectionForLetter(down, 'Z', ascending: false), 0);
    expect(sectionForLetter(down, 'D', ascending: false), 1);
    expect(sectionForLetter(down, '#', ascending: false), 2);
  });
}
