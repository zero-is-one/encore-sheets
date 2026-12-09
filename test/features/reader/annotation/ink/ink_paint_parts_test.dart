import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_paint_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const box = [
    Offset(10, 10),
    Offset(110, 10),
    Offset(110, 60),
    Offset(10, 60),
    Offset(10, 10),
  ];

  test('straight strokes keep their corners; smoothed ones cut them', () {
    // A sharp corner reaches its point; a smoothed one passes inside it.
    bool reaches(Path p) => p.contains(const Offset(109.5, 59.5));
    final sharp = strokePath(box, const InkStyle(straight: true));
    final smooth = strokePath(box, InkStyle.plain);
    expect(reaches(sharp), isTrue);
    expect(reaches(smooth), isFalse);
    expect(sharp.getBounds(), const Rect.fromLTRB(10, 10, 110, 60));
  });

  test('a straight stroke that ends where it began closes up', () {
    final m = strokePath(box, const InkStyle(straight: true))
        .computeMetrics()
        .single;
    expect(m.isClosed, isTrue);
    expect(m.length, closeTo(300, 0.01));
  });

  test('straight survives a save', () {
    const s = InkStyle(straight: true, dashed: true);
    expect(InkStyle.fromJson(s.toJson()), s);
    expect(InkStyle.fromJson(InkStyle.plain.toJson()).straight, isFalse);
  });
}
