import 'dart:math' as math;

import 'package:encore_sheets/features/reader/annotation/ink/ink_geometry.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_live_stroke.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps the paths drawn on it.
class _Canvas extends Fake implements Canvas {
  final paths = <Path>[];

  @override
  void drawPath(Path path, Paint paint) => paths.add(path);
}

const _size = Size(800, 1000);

/// A wavy stroke of [count] points, and pressures that rise along it.
final _points = [
  for (var n = 0; n < 40; n++)
    Offset(0.1 + n * 0.015, 0.4 + 0.05 * math.sin(n / 3)),
];
final _pressures = [for (var n = 0; n < 40; n++) n / 40];

/// What [live] last painted, fed [_points] one at a time as they'd come.
List<Path> _drawLive(LiveStroke live, {bool pressure = false}) {
  late _Canvas canvas;
  for (var n = 2; n <= _points.length; n++) {
    canvas = _Canvas();
    live.paint(
      canvas,
      _size,
      _points.sublist(0, n),
      pressure ? _pressures.sublist(0, n) : const [],
      const [],
      0.6,
    );
  }
  return canvas.paths;
}

Rect _bounds(List<Path> paths) =>
    paths.map((p) => p.getBounds()).reduce((a, b) => a.expandToInclude(b));

double _length(List<Path> paths) => paths.fold(
  0,
  (sum, p) => p.computeMetrics().fold(sum, (s, m) => s + m.length),
);

void main() {
  InkItem look({InkStyle style = InkStyle.plain}) => InkItem(
    kind: InkKind.pen,
    layer: 0,
    color: const Color(0xFF000000),
    width: 3,
    points: const [],
    style: style,
  );

  for (final reach in [0, 2, 4]) {
    test('drawn as it grows, a stroke smoothed by $reach ends up as saved', () {
      final live = _drawLive(LiveStroke(look(), reach));
      final saved = strokeParts(
        look().copyWith(points: smoothPoints(_points, reach)),
        _size,
        1,
        0.6,
      ).map((p) => p.path).toList();
      expect(live, hasLength(1));
      expect(_length(live), closeTo(_length(saved), 1e-3));
      final (a, b) = (_bounds(live), _bounds(saved));
      expect((a.topLeft - b.topLeft).distance, lessThan(1e-3));
      expect((a.bottomRight - b.bottomRight).distance, lessThan(1e-3));
    });
  }

  test('a stroke varied by pressure ends up as saved', () {
    final live = _drawLive(LiveStroke(look(), 2), pressure: true);
    final saved = strokeParts(
      InkItem(
        kind: InkKind.pen,
        layer: 0,
        color: const Color(0xFF000000),
        width: 3,
        points: smoothPoints(_points, 2),
        pressures: _pressures,
      ),
      _size,
      1,
      0.6,
    ).map((p) => p.path).toList();
    expect(live, hasLength(saved.length));
    final (a, b) = (_bounds(live), _bounds(saved));
    expect((a.topLeft - b.topLeft).distance, lessThan(1e-3));
    expect((a.bottomRight - b.bottomRight).distance, lessThan(1e-3));
  });

  test('a dashed stroke drawn as it grows dashes as saved', () {
    const dashed = InkStyle(dashed: true);
    final live = _drawLive(LiveStroke(look(style: dashed), 2));
    final saved = strokeParts(
      look(style: dashed).copyWith(points: smoothPoints(_points, 2)),
      _size,
      1,
      0.6,
    ).map((p) => p.path).toList();
    expect(_length(live), closeTo(_length(saved), 0.05));
  });
}
