import 'package:encore_sheets/core/library/library.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => Library.shared = Library.sample());

  test('a batch of updates rebuilds listeners once, at the end', () {
    final lib = Library.shared = Library.sample();
    final score = lib.scores.last;
    final l = lib.setlists.first;
    var rebuilds = 0;
    lib.addListener(() => rebuilds++);

    lib.batch(() {
      lib.opened(score.id);
      lib.play(l.id, 1);
      // Nothing heard yet: the batch is still running.
      expect(rebuilds, 0);
    });

    expect(rebuilds, 1);
    expect(lib.openId, score.id);
    expect(lib.activeSetlistId, l.id);
  });

  test('a batch with no change rebuilds nothing; nested ones save once', () {
    final lib = Library.shared = Library.sample()..closeSetlist();
    var rebuilds = 0;
    lib.addListener(() => rebuilds++);

    // No setlist open: closing one changes nothing.
    lib.batch(lib.closeSetlist);
    expect(rebuilds, 0);

    lib.batch(() {
      lib.batch(() => lib.play(lib.setlists.first.id, 2));
      expect(rebuilds, 0);
    });
    expect(rebuilds, 1);
  });
}
