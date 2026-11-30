import 'package:encore_sheets/features/ensemble/ensemble_card.dart';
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

  testWidgets('starts with no session: Start session, and Join', (
    tester,
  ) async {
    await pump(tester, EnsembleCard(onClose: () {}));
    expect(find.text('Start session'), findsOneWidget);
    await tester.tap(find.text('Join'));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('spread mode picks a side', (tester) async {
    await pump(tester, EnsembleCard(onClose: () {}));
    expect(find.text('Left page'), findsNothing);
    await tester.tap(find.text('Two-device spread'));
    await tester.pump();
    expect(find.text('This tablet shows the right-hand page'), findsOneWidget);
    await tester.tap(find.text('Left page'));
    await tester.pump();
    expect(find.text('This tablet shows the left-hand page'), findsOneWidget);
    // Back as it was for other tests.
    await tester.tap(find.text('Two-device spread'));
    await tester.pump();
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
