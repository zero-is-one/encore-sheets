import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/pages/restrictions_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

Future<void> _code(WidgetTester tester, String code) async {
  for (final d in code.split('')) {
    await tester.tap(find.text(d));
    await tester.pump();
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(
    () => Restrictions.shared
      ..passcode = null
      ..locked.clear(),
  );

  testWidgets('set a passcode, then lock sharing', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: RestrictionsPage())),
      ),
    );
    await tester.tap(find.text('Set passcode'));
    await tester.pump();
    await _code(tester, '2580');
    expect(find.text('Enter it again'), findsOneWidget);
    await _code(tester, '2580');
    expect(Restrictions.shared.passcode, '2580');

    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.tap(find.text(Restriction.importShare.label(l10n)));
    await tester.pump();
    expect(Restrictions.shared.locks(Restriction.importShare), isTrue);
    expect(Restrictions.shared.any, isTrue);
  });

  testWidgets('Remove passcode, left open while the app was hidden, does '
      'nothing', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    Restrictions.shared
      ..passcode = '2580'
      ..locked.add(Restriction.importShare);
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: RestrictionsPage())),
      ),
    );
    Future<void> remove({required bool hidden}) async {
      await _code(tester, '2580');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove passcode and restrictions'));
      await tester.pumpAndSettle();
      if (hidden) {
        for (final s in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(s);
        }
        await tester.pump();
      }
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Remove'),
        ),
      );
      await tester.pumpAndSettle();
    }

    await remove(hidden: true);
    expect(Restrictions.shared.passcode, '2580');
    expect(Restrictions.shared.any, isTrue);
    // The page asks for the passcode again.
    await remove(hidden: false);
    expect(Restrictions.shared.passcode, isNull);
  });
}
