import 'package:encore_sheets/features/reader/seek/seek_scrub.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const width = 900.0; // 9 segments of 100

  group('short score', () {
    test('is always zoomed and lands on the segment under the finger', () {
      final scrub = SeekScrub(count: 4);
      expect(scrub.zoomed, isTrue);
      scrub.press(260, width); // 4 segments of 225: the second
      expect(scrub.target, 1);
      expect(scrub.magnify(260), isFalse);
      expect(scrub.release(), 1);
    });
  });

  group('long score', () {
    test('drags coarsely across the whole score', () {
      final scrub = SeekScrub(count: 212)..press(0, width);
      expect(scrub.zoomed, isFalse);
      scrub.move(width, width);
      expect(scrub.target, 211);
      scrub.move(width / 2, width);
      expect(scrub.target, 106);
    });

    test('magnifier moves one page per segment width', () {
      final scrub = SeekScrub(count: 212)..press(450, width);
      final start = scrub.target!;
      expect(scrub.magnify(450), isTrue);
      expect(scrub.zoomed, isTrue);
      scrub.move(550, width);
      expect(scrub.target, start + 1);
      scrub.move(240, width);
      expect(scrub.target, start - 2);
      // The window centers on the target.
      expect(scrub.windowStart(scrub.target!), scrub.target! - 4);
      expect(scrub.release(), start - 2);
      expect(scrub.magnified, isFalse);
    });

    test('magnifier window stops at the ends of the score', () {
      final scrub = SeekScrub(count: 212)..press(0, width);
      scrub.magnify(0);
      scrub.move(-500, width);
      expect(scrub.target, 0);
      expect(scrub.windowStart(0), 0);
      expect(scrub.windowStart(211), 212 - SeekScrub.window);
    });
  });

  test('two-up snaps to the left page of a spread', () {
    final scrub = SeekScrub(count: 40, step: 2)..press(450, width);
    expect(scrub.target!.isEven, isTrue);
    scrub.magnify(450);
    final start = scrub.target!;
    scrub.move(550, width);
    expect(scrub.target, start + 2);
  });
}
