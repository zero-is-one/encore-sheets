import 'package:encore_sheets/features/sync/sync_card.dart';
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

  testWidgets('starts unsynced on WebDAV; methods switch', (tester) async {
    await pump(tester, SyncCard(onClose: () {}));
    expect(find.text('Not synced yet'), findsOneWidget);
    expect(find.text('Server'), findsOneWidget);

    await tester.tap(find.text('Nearby device'));
    await tester.pump();
    expect(find.text('Server'), findsNothing);
    expect(find.text('Show a code instead'), findsOneWidget);
    expect(find.text('Code'), findsOneWidget);
    expect(find.text('Using Nearby device'), findsOneWidget);

    await tester.tap(find.text('iCloud Drive'));
    await tester.pump();
    expect(find.textContaining("isn't available yet"), findsOneWidget);

    await tester.tap(find.text('WebDAV folder'));
    await tester.pump();
    expect(find.text('Server'), findsOneWidget);
  });

  testWidgets('Test connection asks for a server first', (tester) async {
    final toasts = <String>[];
    await pump(tester, SyncCard(onClose: () {}, onToast: toasts.add));
    await tester.tap(find.text('Test connection'));
    await tester.pump();
    expect(toasts.single, contains('Enter the server address'));
  });

  testWidgets('Nearby Sync now asks for the other device\'s code', (
    tester,
  ) async {
    final toasts = <String>[];
    await pump(tester, SyncCard(onClose: () {}, onToast: toasts.add));
    await tester.tap(find.text('Nearby device'));
    await tester.pump();
    await tester.tap(find.text('Sync now'));
    await tester.pump();
    expect(toasts.single, contains('Type the code'));
    await tester.tap(find.text('WebDAV folder'));
    await tester.pump();
  });
}
