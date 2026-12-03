import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/widgets/setlist_running_order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

final _setlist = sampleSetlists.first;

Future<void> _pump(
  WidgetTester tester,
  int position, {
  Setlist? setlist,
  ValueChanged<int>? onPick,
}) async {
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 316,
            child: SetlistRunningOrder(
              setlist: setlist ?? _setlist,
              slot: position,
              onPick: onPick ?? (_) {},
            ),
          ),
        ),
      ),
    ),
  );
}

/// Whether the Previous or Next button takes taps.
bool _enabled(WidgetTester tester, String label) => !tester
    .widget<IgnorePointer>(
      find
          .ancestor(of: find.text(label), matching: find.byType(IgnorePointer))
          .first,
    )
    .ignoring;

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    Library.shared = Library.sample();
  });

  testWidgets('Previous is off on the first piece, Next on the last', (
    tester,
  ) async {
    await _pump(tester, 0);
    expect(_enabled(tester, 'Previous'), isFalse);
    expect(_enabled(tester, 'Next'), isTrue);

    await _pump(tester, _setlist.scoreIds.length - 1);
    expect(_enabled(tester, 'Previous'), isTrue);
    expect(_enabled(tester, 'Next'), isFalse);

    await _pump(tester, 1);
    expect(_enabled(tester, 'Previous'), isTrue);
    expect(_enabled(tester, 'Next'), isTrue);
  });

  testWidgets('Next uses the selected occurrence of a repeated score', (
    tester,
  ) async {
    final first = _setlist.scoreIds.first;
    final second = _setlist.scoreIds.firstWhere((id) => id != first);
    final repeated = _setlist.copyWith(
      scoreIds: [first, second, first, second],
    );
    int? picked;
    await _pump(tester, 2, setlist: repeated, onPick: (slot) => picked = slot);
    await tester.tap(find.text('Next'));
    expect(picked, 3);
  });

  testWidgets('the buttons are matching 44px targets with no emoji', (
    tester,
  ) async {
    await _pump(tester, 1);
    Rect button(String label) => tester.getRect(
      find
          .ancestor(of: find.text(label), matching: find.byType(SizedBox))
          .first,
    );
    final prev = button('Previous');
    final next = button('Next');
    expect(prev.height, greaterThanOrEqualTo(44));
    expect(next.height, prev.height);
    expect(next.width, prev.width);
    expect(next.top, prev.top);
    expect(find.textContaining('⏭'), findsNothing);
  });
}
