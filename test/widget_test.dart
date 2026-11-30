import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every setlist references existing scores', () {
    for (final setlist in sampleSetlists) {
      expect(setlist.scores, hasLength(setlist.scoreIds.length));
    }
  });

  test('exactly one score is open and one setlist is active', () {
    expect(sampleScores.where((s) => s.open), hasLength(1));
    expect(sampleSetlists.where((l) => l.active), hasLength(1));
  });

  test('the open test score has a bookmark per page', () {
    final open = sampleScores.firstWhere((s) => s.open);
    expect(sampleBookmarks, hasLength(open.pages));
  });
}
