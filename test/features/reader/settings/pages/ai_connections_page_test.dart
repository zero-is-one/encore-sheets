import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/ai/ai_store.dart';
import 'package:encore_sheets/features/ai/mcp_server.dart';
import 'package:encore_sheets/features/reader/settings/app_settings_card.dart';
import 'package:encore_sheets/features/reader/settings/settings_rows.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  setUp(() {
    Library.shared = Library.sample();
    AiStore.shared = AiStore();
    AiServer.shared = AiServer(port: 0);
  });

  Future<void> openPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Stack(
            children: [Positioned.fill(child: AppSettingsCard(onClose: () {}))],
          ),
        ),
      ),
    );
    await tester.tap(find.text('More'));
    await tester.pump();
    await tester.tap(find.text('Advanced options'));
    await tester.pump();
    await tester.tap(find.text('AI connections'));
    await tester.pump();
  }

  testWidgets('turning the server on shows its address and a code', (
    tester,
  ) async {
    await openPage(tester);
    expect(find.textContaining('/mcp'), findsNothing);

    await tester.tap(find.widgetWithText(SettingsRow, 'Assistant server'));
    for (var i = 0; i < 50 && AiServer.shared.address == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    addTearDown(() => tester.runAsync(AiServer.shared.stop));
    expect(AiStore.shared.enabled, isTrue);
    expect(
      find.textContaining(':${AiServer.shared.boundPort}/mcp'),
      findsWidgets,
    );
    expect(find.text('CONNECT CLAUDE DESKTOP'), findsOneWidget);

    await tester.tap(find.text('Generate connection code'));
    await tester.pump();
    expect(find.textContaining('ENC-'), findsOneWidget);

    AiStore.shared.addAssistant('Claude');
    await tester.pump();
    await tester.tap(find.text('Revoke'));
    await tester.pumpAndSettle();
    // It asks first.
    expect(find.text('Revoke Claude?'), findsOneWidget);
    expect(AiStore.shared.assistants, hasLength(1));
    await tester.tap(find.text('Revoke').last);
    await tester.pumpAndSettle();
    expect(AiStore.shared.assistants, isEmpty);

    // Back goes to Advanced options, not the category.
    await tester.tap(find.text('Advanced options'));
    await tester.pump();
    expect(find.text('Cache'), findsOneWidget);
  });

  testWidgets('a pending proposal can be approved or discarded', (
    tester,
  ) async {
    final ids = [for (final s in Library.shared.scores.take(2)) s.id];
    AiStore.shared
      ..propose(name: 'Gala', scoreIds: ids, assistant: 'Claude')
      ..propose(name: 'Matinee', scoreIds: ids, assistant: 'Claude');
    await openPage(tester);
    expect(find.text('WAITING FOR YOUR APPROVAL'), findsOneWidget);
    expect(find.text('Approve'), findsNWidgets(2));
    expect(find.text('Discard'), findsNWidgets(2));

    // Newest first: Matinee, then Gala.
    await tester.tap(find.text('Approve').first);
    await tester.pump();
    expect(
      Library.shared.setlists.where((l) => l.name == 'Matinee').single.scoreIds,
      ids,
    );
    await tester.tap(find.text('Discard'));
    await tester.pump();
    expect(find.text('WAITING FOR YOUR APPROVAL'), findsNothing);
    expect(Library.shared.setlists.where((l) => l.name == 'Gala'), isEmpty);
    await tester.pump(const Duration(seconds: 3));
  });
}
