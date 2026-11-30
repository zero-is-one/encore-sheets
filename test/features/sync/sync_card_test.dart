import 'package:encore_sheets/features/sync/sync_card.dart';
import 'package:encore_sheets/features/sync/widgets/method_details.dart';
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

  testWidgets('Sync now spins, then shows just now', (tester) async {
    await pump(tester, SyncCard(onClose: () {}));
    expect(find.text('Synced · 2 min ago'), findsOneWidget);

    await tester.tap(find.text('Sync now'));
    await tester.pump();
    expect(find.text('Syncing…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(SyncCard.syncTime);
    expect(find.text('Synced · just now'), findsOneWidget);
  });

  testWidgets('pairing shows a code; methods switch', (tester) async {
    await pump(tester, SyncCard(onClose: () {}));
    expect(find.text('Luke’s iPad'), findsOneWidget);

    await tester.tap(find.text('Pair new device'));
    await tester.pump();
    expect(find.text(NearbyDetails.pairingCode), findsOneWidget);

    await tester.tap(find.text('WebDAV folder'));
    await tester.pump();
    expect(find.text('Luke’s iPad'), findsNothing);
    expect(find.text('Server'), findsOneWidget);
    expect(find.text('Using WebDAV folder'), findsOneWidget);
    expect(
      find.text('Ink, page notes and reader settings stay on this device.'),
      findsOneWidget,
    );
  });
}
