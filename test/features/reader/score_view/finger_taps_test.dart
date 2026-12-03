import 'package:encore_sheets/features/reader/score_view/finger_taps.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Duration ms(int n) => Duration(milliseconds: n);

  test('two fingers down and up together tap with two', () {
    final t = FingerTaps();
    t.down(1, const Offset(100, 100), ms(0));
    t.down(2, const Offset(140, 100), ms(40));
    expect(t.up(1, ms(120)), isFalse);
    expect(t.up(2, ms(150)), isTrue);
    expect(t.most, 2);
  });

  test('three fingers are not a tap', () {
    final t = FingerTaps();
    for (var i = 0; i < 3; i++) {
      t.down(i, Offset(100.0 + 30 * i, 100), ms(20 * i));
    }
    expect(t.up(0, ms(150)), isFalse);
    expect(t.up(1, ms(160)), isFalse);
    expect(t.up(2, ms(170)), isFalse);
  });

  test('one finger is not a two-finger tap', () {
    final t = FingerTaps();
    t.down(1, Offset.zero, ms(0));
    expect(t.up(1, ms(80)), isFalse);
    expect(t.most, 1);
  });

  test('a pinch, a hold or a late finger is not a tap', () {
    final pinch = FingerTaps()
      ..down(1, Offset.zero, ms(0))
      ..down(2, const Offset(50, 0), ms(10))
      ..move(2, const Offset(90, 0));
    pinch.up(1, ms(200));
    expect(pinch.up(2, ms(210)), isFalse);

    final hold = FingerTaps()
      ..down(1, Offset.zero, ms(0))
      ..down(2, const Offset(50, 0), ms(10));
    hold.up(1, ms(900));
    expect(hold.up(2, ms(900)), isFalse);

    final late = FingerTaps()
      ..down(1, Offset.zero, ms(0))
      ..down(2, const Offset(50, 0), ms(300));
    late.up(1, ms(350));
    expect(late.up(2, ms(360)), isFalse);
  });

  test('a cancelled finger spoils the tap', () {
    final t = FingerTaps()
      ..down(1, Offset.zero, ms(0))
      ..down(2, const Offset(50, 0), ms(10))
      ..cancel(1);
    expect(t.up(2, ms(100)), isFalse);
  });

  test('most lasts until the next touch, and a pen or mouse clears it', () {
    final t = FingerTaps()
      ..down(1, Offset.zero, ms(0))
      ..down(2, const Offset(50, 0), ms(10));
    t.up(1, ms(100));
    t.up(2, ms(110));
    expect(t.most, 2);
    t.reset();
    expect(t.most, 0);
    t.down(3, Offset.zero, ms(500));
    expect(t.most, 1);
  });
}
