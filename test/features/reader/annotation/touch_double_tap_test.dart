import 'package:encore_sheets/features/reader/annotation/ink/touch_double_tap.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

Duration ms(int n) => Duration(milliseconds: n);

void main() {
  late TouchDoubleTap taps;
  setUp(() => taps = TouchDoubleTap());

  int? tap(
    int pointer,
    int at, {
    Offset where = const Offset(100, 100),
    int mark = 0,
    int length = 80,
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) {
    taps.down(
      PointerDownEvent(
        pointer: pointer,
        position: where,
        timeStamp: ms(at),
        kind: kind,
      ),
      mark,
    );
    return taps.up(
      PointerUpEvent(
        pointer: pointer,
        position: where,
        timeStamp: ms(at + length),
        kind: kind,
      ),
    );
  }

  test('two quick taps give back the step before the first', () {
    expect(tap(1, 0, mark: 3), isNull);
    expect(tap(2, 200, mark: 4), 3);
  });

  test('a slow second tap starts over', () {
    expect(tap(1, 0), isNull);
    expect(tap(2, 600), isNull);
    expect(tap(3, 800), 0);
  });

  test('taps far apart are not a double tap', () {
    expect(tap(1, 0), isNull);
    expect(tap(2, 200, where: const Offset(300, 100)), isNull);
  });

  test('a long press is not a tap', () {
    expect(tap(1, 0, length: 500), isNull);
    expect(tap(2, 600), isNull);
  });

  test('a pen does not tap', () {
    expect(tap(1, 0, kind: PointerDeviceKind.stylus), isNull);
    expect(tap(2, 200, kind: PointerDeviceKind.stylus), isNull);
  });

  test('a drag is not a tap', () {
    taps.down(
      const PointerDownEvent(pointer: 1, position: Offset(100, 100)),
      0,
    );
    taps.move(const PointerMoveEvent(pointer: 1, position: Offset(160, 100)));
    expect(taps.up(PointerUpEvent(pointer: 1, timeStamp: ms(80))), isNull);
    expect(tap(2, 200), isNull);
  });
}
