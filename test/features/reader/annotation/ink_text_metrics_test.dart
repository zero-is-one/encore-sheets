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
  testWidgets('a note is as big as its text laid out', (tester) async {
    for (final text in ['ab', '音乐', 'שיר']) {
      final tp = inkTextPainter(text, 22, const Color(0xFF000000));
      expect(inkTextSize(text, 22), tp.size, reason: text);
      tp.dispose();
    }
  });
}
