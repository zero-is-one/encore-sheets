import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/search/library_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => Library.shared = Library.sample());

  test('no query: every past search, recent scores, playing setlist first', () {
    final found = searchLibrary('  ', recent: ['bach', 'nocturne']);
    expect(found.recent, ['bach', 'nocturne']);
    expect(
      found.scores.map((s) => s.id),
      Library.shared.scores.take(recentScoreCount).map((s) => s.id),
    );
    expect(found.setlists, hasLength(Library.shared.setlists.length));
    expect(found.setlists.first.active, isTrue);
  });

  test('a query narrows scores, setlists and past searches', () {
    final found = searchLibrary(
      'Minuet',
      recent: ['minuet', 'bach minuet', 'nocturne'],
    );
    expect(found.scores.map((s) => s.title), contains('Minuet in G Major'));
    expect(
      found.scores.every((s) => s.title.toLowerCase().contains('minuet')),
      isTrue,
    );
    // The search typed in full isn't suggested back.
    expect(found.recent, ['bach minuet']);
    expect(found.setlists, isEmpty);
  });

  test('setlists match by name', () {
    final found = searchLibrary('spring', recent: const []);
    expect(found.setlists.map((l) => l.id), ['spring']);
  });
}
