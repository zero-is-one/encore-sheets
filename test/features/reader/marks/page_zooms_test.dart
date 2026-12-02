import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a page keeps one zoom upright and another sideways', () {
    final m = ScoreMarks.empty(1);
    m.zoomsFor(landscape: false)[3] = const PageZoom(2, -0.5, -0.2);
    m.zoomsFor(landscape: true)[3] = const PageZoom(1.5, -0.1, -0.6);

    final back = marksFromJson(1, marksToJson(m));
    expect(back.zoomsFor(landscape: false)[3]?.scale, 2);
    expect(back.zoomsFor(landscape: true)[3]?.scale, 1.5);
    expect(back.zoomsFor(landscape: true)[3]?.dy, -0.6);
  });

  test('zooms saved before orientations count as upright', () {
    final back = marksFromJson(1, {
      'zooms': {
        '0': [2.0, -0.5, -0.5],
      },
    });
    expect(back.zoomsFor(landscape: false)[0]?.scale, 2);
    expect(back.zoomsFor(landscape: true), isEmpty);
  });
}
