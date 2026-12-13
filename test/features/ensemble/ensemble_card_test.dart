import 'package:encore_sheets/features/ensemble/ensemble_card.dart';
import 'package:encore_sheets/features/ensemble/widgets/follow_panel.dart';
import 'package:encore_sheets/features/ensemble/widgets/qr_pattern.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Widget _host(Widget card) => LocalizedApp(
  home: Scaffold(
    body: Stack(children: [Positioned.fill(child: card)]),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(WidgetTester tester, Widget card) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(card));
  }

  testWidgets('starts with three doors; Join someone opens the code', (
    tester,
  ) async {
    await pump(tester, EnsembleCard(onClose: () {}));
    expect(find.text('Lead from this score'), findsOneWidget);
    expect(find.text('Be the remote'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Join someone'));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Scan code'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    expect(find.text('Lead from this score'), findsOneWidget);
  });

  testWidgets('following: be the other page, on a chosen side', (
    tester,
  ) async {
    var spread = false;
    var right = true;
    late StateSetter set;
    await pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return SingleChildScrollView(
            child: FollowPanel(
              leader: 'Maria',
              pages: true,
              scores: true,
              spread: spread,
              rightPage: right,
              onPages: () {},
              onScores: () {},
              onSpread: () => set(() => spread = !spread),
              onSide: (r) => set(() => right = r),
              onShowPage: () {},
              onAskForCopy: () {},
              onLeave: () {},
            ),
          );
        },
      ),
    );
    expect(find.text('Turn pages with the leader'), findsOneWidget);
    expect(find.text('I’m on the left'), findsNothing);
    await tester.tap(find.text('Be the other page'));
    await tester.pump();
    expect(find.text('Show my page'), findsOneWidget);
    await tester.tap(find.text('I’m on the left'));
    await tester.pump();
    expect(right, isFalse);
  });

  test('session codes are read from the QR link or typed', () {
    expect(ensembleCodeIn(ensembleLink('K7QM')), 'K7QM');
    expect(ensembleCodeIn('k7qm'), 'K7QM');
    expect(ensembleCodeIn('hello'), isNull);
  });

  test('the QR code is a real, square code', () {
    final p = QrPainter(ensembleLink('K7QM'));
    expect(p.cells.length, greaterThanOrEqualTo(21));
    expect(p.cells.every((r) => r.length == p.cells.length), isTrue);
    // Finder pattern in the top-left corner.
    expect(p.cells[0][0], isTrue);
  });
}
