import 'package:encore_sheets/features/reader/score_view/page_turn_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a landing sits just below the top of the screen', () {
    expect(landingOffset(0.5, 1000), 476);
    expect(landingOffset(0.5, 1000, margin: 0), 500);
  });

  test('a landing near the top never scrolls above the page', () {
    expect(landingOffset(0.01, 1000), 0);
    expect(landingOffset(-1, 1000), 0);
    expect(landingOffset(2, 1000), 976);
  });
}
