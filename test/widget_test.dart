import 'dart:ui' show Locale;

import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/relative_time.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:flutter_test/flutter_test.dart';

final en = lookupAppLocalizations(const Locale('en'));

void main() {
  setUp(() => Library.shared = Library.sample());

  test('every sample setlist references existing scores', () {
    for (final setlist in sampleSetlists) {
      expect(setlist.scores, hasLength(setlist.scoreIds.length));
    }
  });

  test('one setlist is active, at its second piece', () {
    expect(sampleSetlists.where((l) => l.active), hasLength(1));
    expect(Library.shared.activeSetlist!.position, 2);
  });

  test('the sample marks give the test score a bookmark per page', () {
    expect(sampleBookmarks, hasLength(sampleScores.first.pages));
  });

  test('the library survives a JSON round trip', () {
    final lib = Library.shared..trashScores([3]);
    final back = Library.fromJson(lib.toJson());
    expect(back.scores.map((s) => s.title), lib.scores.map((s) => s.title));
    expect(
      back.setlists.map((l) => l.scoreIds),
      lib.setlists.map((l) => l.scoreIds),
    );
    expect(back.isTrashed(3), isTrue);
    expect(back.activeSetlistId, 'spring');
  });

  test('trash, recover and empty', () {
    final lib = Library.shared;
    final count = lib.scores.length;
    lib.trashScores([1, 2]);
    expect(lib.scores, hasLength(count - 2));
    lib.recover(1);
    expect(lib.tryById(1), isNotNull);
    lib.emptyTrash();
    expect(lib.tryById(2), isNull);
    expect(lib.setlistById('spring')!.scoreIds, isNot(contains(2)));
  });

  test('saving a new setlist gives it an id; add skips duplicates', () {
    final lib = Library.shared;
    final saved = lib.saveSetlist(
      const Setlist(id: 'new', name: 'Gig', meta: 'Fri', scoreIds: [1]),
    );
    expect(saved.id, isNot('new'));
    lib.addToSetlist(saved.id, [1, 2]);
    expect(lib.setlistById(saved.id)!.scoreIds, [1, 2]);
  });

  test('opening a score moves it to the front and marks it open', () {
    Library.shared.opened(5);
    expect(Library.shared.scores.first.id, 5);
    expect(scoreById(5).open, isTrue);
    expect(scoreById(5).lastOpened(en), 'Now');
  });

  test('file names give a title and composer', () {
    expect(scoreNameFromFile('Clair_de_lune - Debussy.pdf'), (
      title: 'Clair de lune',
      composer: 'Debussy',
    ));
    expect(scoreNameFromFile('etude.PDF').title, 'etude');
  });

  test('relative times', () {
    final now = DateTime(2026, 5, 10, 12);
    expect(relativeTime(en, null), 'Never');
    expect(
      relativeTime(en, now.subtract(const Duration(hours: 2)), now: now),
      '2h ago',
    );
    expect(
      relativeTime(en, DateTime(2026, 5, 9, 20), now: now),
      'Yesterday',
    );
    expect(relativeTime(en, DateTime(2026, 5, 6), now: now), '4 days ago');
  });
}
