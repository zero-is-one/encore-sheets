import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_shapes.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_text_metrics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('wide characters count a full em, others 0.6', () {
    expect(estimateTextSize('abcd', 10).width, closeTo(24, 1e-9));
    expect(estimateTextSize('音楽', 10).width, closeTo(20, 1e-9));
    expect(estimateTextSize('아리랑', 10).width, closeTo(30, 1e-9));
    expect(estimateTextSize('a\nbb', 10).height, closeTo(26, 1e-9));
  });

  test('Hebrew and Arabic notes run right to left', () {
    expect(inkTextDirection('שיר'), TextDirection.rtl);
    expect(inkTextDirection('أغنية'), TextDirection.rtl);
    expect(inkTextDirection('rit.'), TextDirection.ltr);
    expect(inkTextDirection('ゆっくり'), TextDirection.ltr);
  });

  // The test font draws every glyph a square, so this checks the box is
  // the laid-out text's, whatever the script, not a per-letter guess.
  testWidgets('a note is as big as its text laid out, plus its margins', (
    tester,
  ) async {
    for (final text in ['ab', '音乐', 'שיר']) {
      final l = layoutInkText(text, 22, const Color(0xFF000000));
      final size = inkTextSize(text, 22);
      expect(size.width, closeTo(l.painter.width + inkTextInset(22) * 2, 0.6));
      expect(size.height, l.painter.height, reason: text);
      l.dispose();
    }
  });

  testWidgets('a fixed box is at least its size and grows to fit', (
    tester,
  ) async {
    const box = InkStyle(boxWidth: 300, boxHeight: 200);
    expect(inkTextSize('rit.', 22, box), const Size(300, 200));
    const narrow = InkStyle(boxWidth: 40, wrap: false);
    expect(inkTextSize('a long line', 22, narrow).width, greaterThan(40));
    const wrapped = InkStyle(boxWidth: 80);
    final w = inkTextSize('one two three four', 22, wrapped);
    expect(w.width, 80);
    expect(w.height, greaterThan(inkTextSize('one', 22, wrapped).height));
  });

  testWidgets('an empty note is one character and one line', (tester) async {
    final empty = inkTextSize('', 22);
    expect(empty, inkTextSize('0', 22));
  });

  testWidgets('a note without fill is hit on its lines only', (tester) async {
    const item = InkItem(
      kind: InkKind.text,
      layer: 0,
      color: Color(0xFF000000),
      width: 40,
      points: [Offset(0.1, 0.1)],
      text: 'a\n\n\nb',
      style: InkStyle(boxWidth: 400),
    );
    final b = item.boundsOn(1);
    final first = Offset(b.left + 0.02, b.top + 0.01);
    final between = Offset(b.left + 0.3, b.center.dy);
    expect(inkTouches(item, first, 0, 1), isTrue);
    expect(inkTouches(item, between, 0, 1), isFalse);
    final filled = item.copyWith(
      style: const InkStyle(boxWidth: 400, fill: Color(0xFFFFFFFF)),
    );
    expect(inkTouches(filled, between, 0, 1), isTrue);
  });

  test('styles keep what a newer version saved', () {
    final s = InkStyle.fromJson(const {'f': 'Lora', 'zz': 3});
    expect(s.toJson(), {'f': 'Lora', 'zz': 3});
  });
}
