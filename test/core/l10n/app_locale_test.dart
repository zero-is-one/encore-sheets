import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  test('every language in Settings has its own strings', () {
    final codes = AppLocalizations.supportedLocales.map((l) => l.languageCode);
    expect(
      appLanguages.map((l) => l.code).toSet(),
      codes.toSet(),
    );
    final en = lookupAppLocalizations(const Locale('en'));
    for (final l in appLanguages.where((l) => l.code != 'en')) {
      final t = lookupAppLocalizations(l.locale);
      expect(t.localeName, l.code);
      // Translated, not the English fallback.
      expect(t.commonCancel, isNot(en.commonCancel), reason: l.english);
      expect(t.commonScoreCount(3), contains('3'), reason: l.english);
    }
  });

  test('device languages pick the app language, else English', () {
    const supported = AppLocalizations.supportedLocales;
    Locale pick(List<Locale> device) => resolveAppLocale(device, supported);
    expect(pick([const Locale('fr', 'CA')]), const Locale('fr'));
    expect(pick([const Locale('xx'), const Locale('de')]), const Locale('de'));
    expect(pick([const Locale('no')]), const Locale('nb'));
    expect(pick([const Locale('iw')]), const Locale('he'));
    expect(pick([const Locale('xx')]), const Locale('en'));
  });

  testWidgets('each language loads in the app', (tester) async {
    for (final l in appLanguages) {
      late String cancel;
      await tester.pumpWidget(
        LocalizedApp(
          locale: l.locale,
          home: Builder(
            builder: (context) {
              cancel = context.l10n.commonCancel;
              return Text(cancel);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(cancel), findsOneWidget, reason: l.english);
    }
  });
}
