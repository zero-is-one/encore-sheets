import 'package:encore_sheets/features/reader/annotation/ink/ink_erase.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_geometry.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_paint_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

InkItem _pen(
  List<Offset> points, {
  List<double> pressures = const [],
  List<double> tilts = const [],
  InkKind kind = InkKind.pen,
}) => InkItem(
  kind: kind,
  layer: 0,
  color: const Color(0xFF000000),
  width: 10,
  points: points,
  pressures: pressures,
  tilts: tilts,
);

void main() {
  test('a line crossing a box between its points meets it', () {
    const box = Rect.fromLTRB(4, 4, 6, 6);
    bool meets(Offset a, Offset b) => lineMeets(box, [a, b]);
    expect(meets(const Offset(0, 5), const Offset(10, 5)), isTrue);
    expect(meets(Offset.zero, const Offset(10, 10)), isTrue);
    expect(meets(const Offset(5, 5), const Offset(20, 5)), isTrue);
    expect(meets(const Offset(0, 5), const Offset(3, 5)), isFalse);
    expect(meets(const Offset(0, 3), const Offset(10, 3)), isFalse);
    expect(meets(const Offset(0, 7), const Offset(3.5, 0)), isFalse);
  });

  group('segment outlines', () {
    test('a round segment covers its line and round ends', () {
      final p = Path();
      addSegment(
        p,
        const Offset(10, 10),
        const Offset(50, 10),
        10,
        round: true,
      );
      expect(p.contains(const Offset(30, 14)), isTrue);
      expect(p.contains(const Offset(30, 16)), isFalse);
      // Round ends reach half the width past each point, not into the
      // corners.
      expect(p.contains(const Offset(6, 10)), isTrue);
      expect(p.contains(const Offset(6, 14)), isFalse);
      // Under both an end's disc and the line's body: the two wind alike,
      // so they add up instead of cancelling out.
      expect(p.contains(const Offset(12, 11)), isTrue);
      expect(p.contains(const Offset(48, 8)), isTrue);
    });

    test('a square segment reaches half its width past each end', () {
      final p = Path();
      addSegment(
        p,
        const Offset(10, 10),
        const Offset(50, 10),
        10,
        round: false,
      );
      expect(p.contains(const Offset(6, 14)), isTrue);
      expect(p.contains(const Offset(54, 6)), isTrue);
      expect(p.contains(const Offset(56, 10)), isFalse);
    });

    test('overlapping pieces fill as one shape, with no holes', () {
      // Segments going every way: their pieces all wind alike, so where
      // they overlap stays filled.
      final p = Path();
      const pts = [
        Offset(10, 10),
        Offset(60, 10),
        Offset(60, 60),
        Offset(15, 15),
        Offset(10, 60),
      ];
      for (var n = 1; n < pts.length; n++) {
        addSegment(p, pts[n - 1], pts[n], 12, round: true);
      }
      for (final at in [
        ...pts,
        const Offset(60, 12),
        const Offset(58, 58),
        const Offset(16, 16),
        const Offset(35, 35),
      ]) {
        expect(p.contains(at), isTrue, reason: '$at');
      }
    });
  });

  group('stroke parts', () {
    const size = Size(800, 1000);
    const pts = [Offset(0.1, 0.1), Offset(0.2, 0.1), Offset(0.3, 0.2)];

    test('a line of one width is one stroked path, kept with the item', () {
      final i = _pen(pts);
      final parts = strokeParts(i, size, 1, 0.6);
      expect(parts, hasLength(1));
      expect(parts.single.width, 10);
      expect(identical(strokeParts(i, size, 1, 0.6), parts), isTrue);
      expect(identical(strokeParts(i, size * 2, 2, 0.6), parts), isFalse);
    });

    test('pressure makes one filled outline, thinner where light', () {
      final i = _pen(pts, pressures: const [0.1, 0.1, 1]);
      final parts = strokeParts(i, size, 1, 1);
      expect(parts, hasLength(1));
      expect(parts.single.width, isNull);
      final path = parts.single.path;
      // Light: 0.14 × 10 wide. Firm: up to 14 wide.
      expect(path.contains(const Offset(120, 100)), isTrue);
      expect(path.contains(const Offset(120, 103)), isFalse);
      expect(path.contains(const Offset(200, 150)), isTrue);
      expect(path.contains(const Offset(202.3, 148.1)), isTrue);
    });

    test('tilt draws runs of one shade, lighter where tilted', () {
      final i = _pen(pts, tilts: const [0, 0, 1]);
      final parts = strokeParts(i, size, 1, 0);
      expect(parts, hasLength(2));
      expect(parts.first.alpha, 1);
      expect(parts.last.alpha, lessThan(1));
    });

    test('a highlighter never takes tilt', () {
      final i = _pen(pts, tilts: const [1, 1, 1], kind: InkKind.highlighter);
      expect(strokeParts(i, size, 1, 0).single.width, 10);
    });
  });

  test('dashing on from a phase carries the pattern over', () {
    // Width 4: dashes and gaps of 10.
    final whole = Path()
      ..moveTo(0, 0)
      ..lineTo(100, 0);
    final first = Path()
      ..moveTo(0, 0)
      ..lineTo(35, 0);
    final rest = Path()
      ..moveTo(35, 0)
      ..lineTo(100, 0);
    final a = dashedFrom(first, 4);
    expect(a.end, 15);
    final b = dashedFrom(rest, 4, a.end);
    double length(Path p) =>
        p.computeMetrics().fold(0, (sum, m) => sum + m.length);
    expect(
      length(a.dashes) + length(b.dashes),
      closeTo(length(dashed(whole, 4)), 1e-3),
    );
    // 35 to 40 is still a gap; the next dash runs 40 to 50.
    expect(b.dashes.getBounds().left, closeTo(40, 1e-3));
  });

  group('simplifyStroke', () {
    test('drops points filled in along a straight line', () {
      final i = _pen(
        [for (var n = 0; n <= 20; n++) Offset(0.1 + n * 0.01, 0.3)],
        pressures: [for (var n = 0; n <= 20; n++) 0.5],
      );
      final s = simplifyStroke(i);
      expect(s.points, [i.points.first, i.points.last]);
      expect(s.pressures, const [0.5, 0.5]);
    });

    test('keeps corners and pressure changes', () {
      final i = _pen(
        const [
          Offset(0.1, 0.1),
          Offset(0.15, 0.1),
          Offset(0.2, 0.1),
          Offset(0.25, 0.1),
          Offset(0.2, 0.2),
        ],
        pressures: const [0.5, 0.5, 0.5, 0.9, 0.9],
      );
      final s = simplifyStroke(i);
      // The middle point is filler; the pressure change and the corner
      // stay.
      expect(s.points, const [
        Offset(0.1, 0.1),
        Offset(0.2, 0.1),
        Offset(0.25, 0.1),
        Offset(0.2, 0.2),
      ]);
      expect(s.pressures, const [0.5, 0.5, 0.9, 0.9]);
    });

    test('a stroke with nothing to drop comes back as it was', () {
      final i = _pen(pts3);
      expect(identical(simplifyStroke(i), i), isTrue);
    });
  });

  test('pieces cut by the eraser keep no filled-in points', () {
    final i = _pen(const [Offset(0.1, 0.5), Offset(0.9, 0.5)]);
    final kept = eraseAlong([i], const [Offset(0.5, 0.5)], 0.015, 0.77)!;
    expect(kept, hasLength(2));
    for (final piece in kept) {
      expect(piece.points, hasLength(2));
    }
    expect(kept.first.points.first, const Offset(0.1, 0.5));
    expect(kept.last.points.last, const Offset(0.9, 0.5));
  });
}

const pts3 = [Offset(0.1, 0.1), Offset(0.2, 0.15), Offset(0.3, 0.1)];
