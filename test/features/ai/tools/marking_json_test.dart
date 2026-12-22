import 'package:encore_sheets/features/ai/tools/marking_json.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an arrow’s head is even on a page of any shape', () {
    const aspect = 1.6;
    final arrow = MarkingJson.make(
      {
        'type': 'shape',
        'shape': 'arrow',
        'at': [0.2, 0.2],
        'to': [0.6, 0.7],
      },
      0,
      aspect,
    ).single;
    // As far as each wing's end is from the tip, on the page itself.
    double wing(int n) =>
        (arrow.points[n] - arrow.points[1]).scale(1, 1 / aspect).distance;
    expect(wing(2), closeTo(0.025, 1e-9));
    expect(wing(4), closeTo(0.025, 1e-9));
  });
}
