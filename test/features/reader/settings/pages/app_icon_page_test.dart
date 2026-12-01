import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/features/reader/settings/app_icon/app_icon_choice.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/settings/pages/app_icon_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

/// Records icon changes instead of asking the platform.
class _FakeSwitcher extends AppIconSwitcher {
  _FakeSwitcher({this.isSupported = true});

  final bool isSupported;
  final calls = <AppIconChoice>[];

  @override
  bool get supported => isSupported;

  @override
  Future<AppIconChoice> current() async => calls.lastOrNull ?? .standard;

  @override
  Future<void> set(AppIconChoice choice) async => calls.add(choice);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => GeneralSettings.shared.appIcon = AppIconChoice.standard);
  tearDown(() => AppIconSwitcher.instance = AppIconSwitcher());

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    const LocalizedApp(
      home: Scaffold(body: SingleChildScrollView(child: AppIconPage())),
    ),
  );

  testWidgets('picking an icon switches it and saves the choice', (
    tester,
  ) async {
    final fake = _FakeSwitcher();
    AppIconSwitcher.instance = fake;
    await pump(tester);
    final l10n = lookupAppLocalizations(const Locale('en'));
    for (final c in AppIconChoice.values) {
      expect(find.text(c.label(l10n)), findsOneWidget);
    }

    await tester.tap(find.text('Amber'));
    await tester.pump();
    expect(fake.calls, [AppIconChoice.amber]);
    expect(GeneralSettings.shared.appIcon, AppIconChoice.amber);
    expect(GeneralSettings.shared.toJson()['appIcon'], 'amber');

    // The current icon again: nothing to do.
    await tester.tap(find.text('Amber'));
    await tester.pump();
    expect(fake.calls, hasLength(1));
  });

  testWidgets('desktop says the choice is on tablets', (tester) async {
    AppIconSwitcher.instance = _FakeSwitcher(isSupported: false);
    await pump(tester);
    expect(find.text('App icon choice is on tablets.'), findsOneWidget);
    expect(find.text('Amber'), findsNothing);
  });

  test('platform names map back to choices', () {
    expect(AppIconChoice.fromPlatform(null), AppIconChoice.standard);
    expect(AppIconChoice.fromPlatform('IconLight'), AppIconChoice.light);
    expect(
      AppIconChoice.fromPlatform('com.encoresheets.encore_sheets.IconAmber'),
      AppIconChoice.amber,
    );
    expect(
      AppIconChoice.fromPlatform('com.encoresheets.encore_sheets.DEFAULT'),
      AppIconChoice.standard,
    );
  });

  test('the choice survives a settings round trip', () {
    final g = GeneralSettings()..appIcon = AppIconChoice.light;
    final back = GeneralSettings()..fromJson(g.toJson());
    expect(back.appIcon, AppIconChoice.light);
  });
}
