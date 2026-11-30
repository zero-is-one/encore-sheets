import 'package:encore_sheets/features/reader/widgets/autoscroll_transport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<List<String>> pump(
    WidgetTester tester, {
    required bool setlist,
  }) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AutoscrollTransport(
              scrolling: false,
              seconds: 18,
              next: true,
              onPlay: () => calls.add('play'),
              onSlower: () => calls.add('slower'),
              onFaster: () => calls.add('faster'),
              onClose: () => calls.add('close'),
              onNext: setlist ? () => calls.add('next') : null,
            ),
          ),
        ),
      ),
    );
    return calls;
  }

  testWidgets('transport plays, changes speed, and closes', (tester) async {
    final calls = await pump(tester, setlist: true);
    expect(find.text('18 s / screen'), findsOneWidget);
    await tester.tap(find.byTooltip('Start scrolling'));
    await tester.tap(find.byTooltip('Slower'));
    await tester.tap(find.byTooltip('Faster'));
    await tester.tap(find.byTooltip('Continues to the next setlist piece'));
    await tester.tap(find.byTooltip('Close'));
    expect(calls, ['play', 'slower', 'faster', 'next', 'close']);
  });

  testWidgets('next-piece button only shows in a setlist', (tester) async {
    await pump(tester, setlist: false);
    expect(find.byTooltip('Continues to the next setlist piece'), findsNothing);
  });
}
