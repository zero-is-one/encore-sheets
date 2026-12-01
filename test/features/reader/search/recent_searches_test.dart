import 'package:encore_sheets/features/reader/search/recent_searches.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final recent = RecentSearches.shared;
  setUp(recent.clear);

  test('newest first, once each (any case), blanks ignored', () {
    recent
      ..add('bach')
      ..add('  ')
      ..add('nocturne')
      ..add('Bach ');
    expect(recent.queries, ['Bach', 'nocturne']);
  });

  test('keeps the last ten', () {
    for (var i = 0; i < 12; i++) {
      recent.add('q$i');
    }
    expect(recent.queries, hasLength(RecentSearches.keep));
    expect(recent.queries.first, 'q11');
    expect(recent.queries.last, 'q2');
  });

  test('remove and clear', () {
    recent
      ..add('a')
      ..add('b')
      ..remove('a');
    expect(recent.queries, ['b']);
    recent.clear();
    expect(recent.queries, isEmpty);
  });
}
