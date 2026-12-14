import 'package:encore_sheets/features/reader/marks/crop_draft.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _saved = Rect.fromLTRB(0.1, 0.1, 0.9, 0.9);

/// A crop opened on page 3 of a spread; page 4 has a saved crop.
CropDraft _spread() => CropDraft(
  page: 2,
  saved: (p) => p == 3
      ? (rect: _saved, angle: 1.5)
      : (rect: CropDraft.initial, angle: 0),
);

void main() {
  test('each page of a spread keeps its own box', () {
    final c = _spread();
    c.rect = const Rect.fromLTRB(0.2, 0.2, 0.8, 0.8);
    c.select(3);
    expect(c.rect, _saved);
    expect(c.angle, 1.5);
    c.angle = -2;
    c.select(2);
    expect(c.rect, const Rect.fromLTRB(0.2, 0.2, 0.8, 0.8));
    expect(c.angle, 0);
    expect(c.boxes[3], (rect: _saved, angle: -2.0));
  });

  test('Done saves the page crop opened on and pages changed', () {
    final c = _spread();
    expect(c.changed, {2});
    // Only looking at the other page leaves its crop alone.
    c.select(3);
    expect(c.changed, {2});
    c.rect = const Rect.fromLTRB(0, 0, 1, 1);
    expect(c.changed, {2, 3});
  });
}
