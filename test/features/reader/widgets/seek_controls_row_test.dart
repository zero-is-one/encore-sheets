import 'package:encore_sheets/features/reader/widgets/back_pill.dart';
import 'package:encore_sheets/features/reader/widgets/seek_controls_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _seek = Key('seek');
const _play = Key('play');

Future<void> _pump(
  WidgetTester tester,
  double width, {
  String? label,
  TextDirection direction = TextDirection.ltr,
  VoidCallback? onBack,
}) => tester.pumpWidget(
  LocalizedApp(
    home: Scaffold(
      body: Directionality(
        textDirection: direction,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: SeekControlsRow(
              seek: const SizedBox(key: _seek),
              play: const SizedBox.square(key: _play, dimension: 48),
              back: label == null
                  ? null
                  : BackPill(
                      label: label,
                      tooltip: 'Back to $label',
                      onTap: onBack ?? () {},
                    ),
            ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  void useWindow(WidgetTester tester) {
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('on a wide screen the bar stays put beside the pill', (
    tester,
  ) async {
    useWindow(tester);
    await _pump(tester, 1300);
    final before = tester.getRect(find.byKey(_seek));
    await _pump(tester, 1300, label: 'p. 3');
    expect(tester.getRect(find.byKey(_seek)), before);
    expect(tester.getRect(find.byType(BackPill)).right, before.left - 8);
  });

  for (final direction in TextDirection.values) {
    for (final width in [336.0, 416.0, 776.0, 1000.0]) {
      testWidgets('nothing overlaps at $width ${direction.name}', (
        tester,
      ) async {
        useWindow(tester);
        await _pump(
          tester,
          width,
          label: 'A score with quite a long title, in C sharp minor',
          direction: direction,
        );
        final rects = [
          tester.getRect(find.byType(BackPill)),
          tester.getRect(find.byKey(_seek)),
          tester.getRect(find.byKey(_play)),
        ];
        final row = direction == TextDirection.ltr
            ? rects
            : rects.reversed.toList();
        expect(row.first.left, greaterThanOrEqualTo(0));
        expect(row[0].right, lessThanOrEqualTo(row[1].left - 7.9));
        expect(row[1].right, lessThanOrEqualTo(row[2].left - 7.9));
        expect(row.last.right, lessThanOrEqualTo(width + 0.1));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a tap goes back', (tester) async {
    useWindow(tester);
    var taps = 0;
    await _pump(tester, 776, label: 'p. 3', onBack: () => taps++);
    await tester.tap(find.byTooltip('Back to p. 3'));
    expect(taps, 1);
  });
}
