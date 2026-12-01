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
}
