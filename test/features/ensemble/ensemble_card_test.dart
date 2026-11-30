import 'package:encore_sheets/features/ensemble/ensemble_card.dart';
import 'package:encore_sheets/features/ensemble/widgets/qr_pattern.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget card) => MaterialApp(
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

  testWidgets('Lead shows code, QR and followers', (tester) async {
    await pump(tester, EnsembleCard(onClose: () {}));
    expect(find.text(EnsembleCard.sessionCode), findsOneWidget);
    expect(find.byType(QrPattern), findsOneWidget);
    expect(find.text('2 FOLLOWING'), findsOneWidget);
    expect(find.text('Cello tablet'), findsOneWidget);

    await tester.tap(find.text('End session'));
    await tester.pump();
    expect(find.text('Start session'), findsOneWidget);
  });

  testWidgets('joining with a code follows it, Leave goes back', (
    tester,
  ) async {
    final toasts = <String>[];
    await pump(tester, EnsembleCard(onClose: () {}, onToast: toasts.add));
    await tester.tap(find.text('Join'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'k7qm');
    await tester.pump();
    await tester.tap(find.text('Join').last);
    await tester.pump();
    expect(find.text('Following K7QM'), findsOneWidget);
    expect(toasts, ['Following K7QM']);

    await tester.tap(find.text('Leave'));
    await tester.pump();
    expect(find.text('Following K7QM'), findsNothing);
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
  });
}
