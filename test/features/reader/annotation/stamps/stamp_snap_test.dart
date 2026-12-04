import 'package:encore_sheets/features/reader/annotation/stamps/stamp_snap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // One design point across and down a page (800 × 1035).
  const px = 1 / 800;
  const py = 1 / 1035;
  ({Offset at, List<SnapGuide> guides}) snap(Offset at, List<Offset> others) =>
      snapStamp(at, others, aspect: 800 / 1035);

  test('a stamp near a neighbour in its row sits level with it', () {
    final s = snap(const Offset(0.6, 0.5 + 6 * py), const [Offset(0.3, 0.5)]);
    expect(s.at, const Offset(0.6, 0.5));
    expect(s.guides, [(from: const Offset(0.3, 0.5), to: s.at)]);
  });

  test('too high, too far along, or alone: it stays put', () {
    const at = Offset(0.6, 0.5);
    expect(snap(at, [at.translate(0, 14 * py)]).at, at);
    expect(snap(at, [at.translate(-400 * px, 2 * py)]).at, at);
    expect(snap(at, const []).guides, isEmpty);
  });

  test('the nearest row wins', () {
    final s = snap(const Offset(0.5, 0.5), [
      const Offset(0.2, 0.5 + 8 * py),
      const Offset(0.8, 0.5 - 3 * py),
    ]);
    expect(s.at.dy, closeTo(0.5 - 3 * py, 1e-12));
  });

  test('a stamp just off one above or below lines up under it', () {
    final s = snap(const Offset(0.5 + 5 * px, 0.5), [
      const Offset(0.5, 0.5 - 60 * py),
    ]);
    expect(s.at.dx, 0.5);
    expect(s.at.dy, 0.5);
    expect(s.guides, hasLength(1));
  });

  test('it can line up in both directions at once', () {
    final s = snap(const Offset(0.5 + 3 * px, 0.5 + 3 * py), [
      const Offset(0.2, 0.5),
      const Offset(0.5, 0.4),
    ]);
    expect(s.at, const Offset(0.5, 0.5));
    expect(s.guides, hasLength(2));
  });
}
