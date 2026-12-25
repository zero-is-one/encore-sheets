import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/browse/browse_controls.dart';
import 'package:encore_sheets/features/reader/browse/browse_models.dart';
import 'package:encore_sheets/features/reader/browse/filters/score_filters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('score_browse_test');
    await AppStorage.init(dir: dir);
    Library.shared = Library.sample();
  });

  tearDown(() async {
    AppStorage.reset();
    Library.shared = Library.sample();
    await dir.delete(recursive: true);
  });

  /// Saves to disk and starts over with the same libraries.
  Future<void> restart() async {
    await AppStorage.flush();
    AppStorage.reset();
    await AppStorage.init(dir: dir);
    Library.shared = Library.fromJson(Library.shared.toJson());
  }

  test('each library keeps its sort and direction, not its filters', () async {
    final uid = Library.shared.libraries.single.uid;
    final all = SortChoice.scores(ScoreBrowse.of(''), () {});
    all.onSort(ScoreSort.added);
    ScoreBrowse.of('').filters = const ScoreFilters(ratings: {5});
    final mine = SortChoice.scores(ScoreBrowse.of(uid), () {});
    mine.onSort(ScoreSort.composer);
    mine.onAscending!(false);

    await restart();
    expect(ScoreBrowse.of('').sort, ScoreSort.added);
    expect(ScoreBrowse.of('').ascending, isFalse);
    expect(ScoreBrowse.of('').filters.isEmpty, isTrue);
    expect(ScoreBrowse.of(uid).sort, ScoreSort.composer);
    expect(ScoreBrowse.of(uid).ascending, isFalse);

    // Sorting one library leaves the others' as they were.
    SortChoice.scores(ScoreBrowse.of(''), () {}).onSort(ScoreSort.key);
    await restart();
    expect(ScoreBrowse.of('').sort, ScoreSort.key);
    expect(ScoreBrowse.of(uid).sort, ScoreSort.composer);
  });

  test('an unknown saved sort, or a damaged one, is Title A to Z', () {
    AppStorage.write('score-browse', {
      '': {'sort': 'from the future', 'ascending': false},
      'a': {'sort': 3},
      'b': 'nonsense',
      'c': {'sort': 'added', 'ascending': 'no'},
    });
    for (final uid in ['', 'a', 'b', 'none saved']) {
      expect(ScoreBrowse.of(uid).sort, ScoreSort.title, reason: uid);
      expect(ScoreBrowse.of(uid).ascending, isTrue, reason: uid);
    }
    expect(ScoreBrowse.of('c').sort, ScoreSort.added);
    expect(ScoreBrowse.of('c').ascending, isFalse);
  });

  test('a deleted library\'s sort is not saved', () {
    ScoreBrowse.of('gone').sortBy(ScoreSort.rating);
    ScoreBrowse.save();
    expect(AppStorage.read('score-browse')!.keys, isNot(contains('gone')));
  });
}
