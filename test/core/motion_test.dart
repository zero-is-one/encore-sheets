import 'package:encore_sheets/core/motion.dart';
import 'package:encore_sheets/core/widgets/encore_switch.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() => Motion.reduced = false);

  testWidgets('motion() is zero when animations are off', (tester) async {
    late Duration on, off;
    await tester.pumpWidget(
      Column(
        children: [
          Builder(
            builder: (c) {
              on = motion(c, const Duration(milliseconds: 150));
              return const SizedBox();
            },
          ),
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MotionScope(
              child: Builder(
                builder: (c) {
                  off = motion(c, const Duration(milliseconds: 150));
                  return const SizedBox();
                },
              ),
            ),
          ),
        ],
      ),
    );
    expect(on, const Duration(milliseconds: 150));
    expect(off, Duration.zero);
    expect(Motion.reduced, isTrue);
  });

  testWidgets('a switch snaps over with Reduce motion', (tester) async {
    Widget app(bool value) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Center(
          child: EncoreSwitch(value: value, onTap: () {}),
        ),
      ),
    );
    await tester.pumpWidget(app(false));
    await tester.pumpWidget(app(true));
    // No frames needed: nothing is left animating.
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
