import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/widgets/setlist_running_order.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

final _setlist = sampleSetlists.first;

Future<void> _pump(WidgetTester tester, int position) async {
  final score = Library.shared.tryById(_setlist.scoreIds[position])!;
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 316,
            child: SetlistRunningOrder(setlist: _setlist, current: score),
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
