import 'package:encore_sheets/features/ai/tools/marking_json.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_draw.dart';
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

  test('a stamp of words is centered where it was asked for', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const aspect = 1.6;
    Offset at(String id, double size) => MarkingJson.make(
      {
        'type': 'stamp',
        'stamp_id': id,
        'at': [0.5, 0.4],
        'size': size,
      },
      0,
      aspect,
    ).single.points.single;
    for (final size in [20.0, 60.0]) {
      final s = textStampSize('cresc.', size);
      expect(s.width, greaterThan(size));
      final p = at('cresc.', size);
      expect(p.dx + s.width / 800 / 2, closeTo(0.5, 1e-9));
      expect(p.dy + s.height / 800 * aspect / 2, closeTo(0.4, 1e-9));
    }
    // A glyph is painted centered on its point already.
    expect(at('smufl:dynamicMF', 40), const Offset(0.5, 0.4));
  });
}
