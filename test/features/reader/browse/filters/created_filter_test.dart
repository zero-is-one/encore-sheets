import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/features/reader/browse/filters/created_filter.dart';
import 'package:encore_sheets/features/reader/browse/filters/score_filters.dart';
import 'package:encore_sheets/features/reader/browse/filters/setlist_filters.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 4, 15);

void main() {
  test('last N days', () {
    const c = CreatedFilter.lastDays(7);
    expect(c.matches(_now.subtract(const Duration(days: 6)), now: _now), true);
    expect(c.matches(_now.subtract(const Duration(days: 8)), now: _now), false);
    expect(c.matches(null, now: _now), isFalse);
  });

  test('today means since midnight', () {
    const c = CreatedFilter.today;
    expect(c.matches(DateTime(2026, 12, 4), now: _now), isTrue);
    expect(c.matches(DateTime(2026, 12, 3, 23, 59), now: _now), isFalse);
    expect(c.matches(_now.add(const Duration(hours: 1)), now: _now), isFalse);
  });

  test('a range includes both whole days, either way round', () {
    final c = CreatedFilter.between(
      DateTime(2026, 3, 12),
      DateTime(2026, 3, 3),
    );
    expect(c.from, DateTime(2026, 3, 3));
    expect(c.matches(DateTime(2026, 3, 3), now: _now), isTrue);
    expect(c.matches(DateTime(2026, 3, 12, 23, 59), now: _now), isTrue);
    expect(c.matches(DateTime(2026, 3, 13), now: _now), isFalse);
    expect(c.matches(DateTime(2026, 3, 2, 23, 59), now: _now), isFalse);
    expect(
      c,
      CreatedFilter.between(DateTime(2026, 3, 3, 9), DateTime(2026, 3, 12)),
    );
  });

  test('scores filter on when they were added', () {
    final f = ScoreFilters(
      created: CreatedFilter.between(
        DateTime(2026, 1, 1),
        DateTime(2026, 6, 30),
      ),
    );
    expect(f.isEmpty, isFalse);
    Score score(DateTime? at) => Score(id: 1, title: 'T', addedAt: at);
    expect(f.matches(score(DateTime(2026, 4, 1)), now: _now), isTrue);
    expect(f.matches(score(DateTime(2026, 8, 1)), now: _now), isFalse);
    expect(f.matches(score(null), now: _now), isFalse);
    expect(f.copyWith(clearCreated: true).isEmpty, isTrue);
  });

  test('setlists filter on when they were made, kept in JSON', () {
    const f = SetlistFilters(created: CreatedFilter.lastDays(30));
    Setlist list(DateTime? at) =>
        Setlist(id: 'a', name: 'A', meta: '', scoreIds: const [], addedAt: at);
    final recent = list(_now.subtract(const Duration(days: 3)));
    expect(f.matches(recent, now: _now), isTrue);
    expect(f.matches(list(DateTime(2025)), now: _now), isFalse);
    expect(Setlist.fromJson(recent.toJson()).addedAt, recent.addedAt);
    expect(list(null).toJson().containsKey('addedAt'), isFalse);
  });
}
