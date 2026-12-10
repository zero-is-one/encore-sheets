import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:encore_sheets/features/reader/marks/split_menu.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nearestGap picks the middle of the nearest gap a split can use', () {
    const lines = [
      (top: 0.05, bottom: 0.15), // gap middle 0.175: too high
      (top: 0.2, bottom: 0.4), // gap middle 0.45
      (top: 0.5, bottom: 0.7), // gap middle 0.75
      (top: 0.8, bottom: 0.95),
    ];
    expect(nearestGap(0.5, lines), closeTo(0.45, 1e-9));
    expect(nearestGap(0.7, lines), closeTo(0.75, 1e-9));
    expect(nearestGap(0.5, const [(top: 0.1, bottom: 0.9)]), isNull);
    expect(nearestGap(0.5, const []), isNull);
  });

  test(
    'pages with no stop survive saving, reordering and Reset every page',
    () {
      final m = ScoreMarks.empty(1)
        ..splits[0] = 0.3
        ..noStops.add(2);
      expect(m.stopsAt(2), isFalse);
      expect(m.stopsAt(0), isTrue);

      final back = marksFromJson(1, marksToJson(m));
      expect(back.noStops, {2});
      expect(back.splits, {0: 0.3});

      // Page 2 moves to the front.
      back.remapPages([2, 0, 1]);
      expect(back.noStops, {0});

      back.useSplitEverywhere(1, 3);
      expect(back.splits, {0: 0.3, 1: 0.3, 2: 0.3});

      back.resetSplits();
      expect(back.splits, isEmpty);
      expect(back.noStops, isEmpty);
    },
  );
}
