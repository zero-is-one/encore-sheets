import 'package:encore_sheets/features/reader/score_view/tap_burst.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime(2026);
  DateTime at(int ms) => t0.add(Duration(milliseconds: ms));

  test('three quick taps make a burst, then it counts again', () {
    final b = TapBurst();
    expect(b.tap(at(0)), isFalse);
    expect(b.tap(at(300)), isFalse);
    expect(b.tap(at(600)), isTrue);
    expect(b.tap(at(900)), isFalse);
  });

  test('slow taps never add up', () {
    final b = TapBurst();
    expect(b.tap(at(0)), isFalse);
    expect(b.tap(at(1500)), isFalse);
    expect(b.tap(at(3600)), isFalse);
    expect(b.tap(at(5700)), isFalse);
  });
}
