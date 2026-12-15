import 'package:encore_sheets/features/reader/annotation/rail/rail_dock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// An upright rail at the right of a short window: its grip is near the top.
RailDrop? _find(Offset finger, {Offset from = const Offset(960, 30)}) =>
    RailDrop.find(
      finger: finger,
      from: from,
      area: const Size(1000, 640),
      insets: const EdgeInsets.all(12),
      axis: Axis.vertical,
      at: const Offset(1, 0.5),
      length: 610,
      thickness: 54,
    );

void main() {
  test('sliding a long rail sideways doesn’t turn it onto the top', () {
    expect(_find(const Offset(500, 28)), isNull);
    expect(_find(const Offset(20, 25))?.edge, RailEdge.left);
  });

  test('pulled to the bottom it lands flat, centered near the middle', () {
    final drop = _find(const Offset(520, 630))!;
    expect(drop.edge, RailEdge.bottom);
    expect(drop.along, 0.5);
    expect(drop.rect, const Rect.fromLTWH(195, 574, 610, 54));
  });

  test('it never lands longer than the edge', () {
    final drop = RailDrop.find(
      finger: const Offset(200, 5),
      from: const Offset(200, 300),
      area: const Size(400, 640),
      insets: const EdgeInsets.all(12),
      axis: Axis.vertical,
      at: const Offset(1, 0.5),
      length: 610,
      thickness: 54,
    )!;
    expect(drop.rect, const Rect.fromLTWH(12, 12, 376, 54));
  });
}
