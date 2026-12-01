import 'package:encore_sheets/features/reader/practice/piano/piano_touches.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> events;
  late PianoTouches touches;

  setUp(() {
    events = [];
    touches = PianoTouches(
      onDown: (m) => events.add('+$m'),
      onUp: (m) => events.add('-$m'),
    );
  });

  test('a slide plays each key it enters and releases the one it left', () {
    touches
      ..down(1, 60)
      ..move(1, 60)
      ..move(1, 62)
      ..move(1, 64)
      ..up(1);
    expect(events, ['+60', '-60', '+62', '-62', '+64', '-64']);
    expect(touches.held, isEmpty);
  });

  test('several fingers play at once', () {
    touches
      ..down(1, 60)
      ..down(2, 64)
      ..down(3, 67);
    expect(touches.held, unorderedEquals([60, 64, 67]));
    touches.up(2);
    expect(touches.held, unorderedEquals([60, 67]));
    expect(events, ['+60', '+64', '+67', '-64']);
  });

  test('a key two fingers share sounds once, until both leave', () {
    touches
      ..down(1, 60)
      ..down(2, 62)
      ..move(2, 60);
    expect(events, ['+60', '+62', '-62']);
    touches.up(1);
    expect(touches.held, [60]);
    touches.up(2);
    expect(events.last, '-60');
  });

  test('sliding off the keys releases, sliding back plays again', () {
    touches
      ..down(1, 60)
      ..move(1, null)
      ..move(1, 60)
      ..up(1);
    expect(events, ['+60', '-60', '+60', '-60']);
  });

  test('moves of an unknown finger and repeat ups do nothing', () {
    touches
      ..move(9, 60)
      ..up(9)
      ..down(1, null)
      ..up(1)
      ..up(1);
    expect(events, isEmpty);
  });

  test('cancelAll lifts every finger', () {
    touches
      ..down(1, 60)
      ..down(2, 61)
      ..cancelAll();
    expect(touches.held, isEmpty);
    expect(events, ['+60', '+61', '-60', '-61']);
  });
}
