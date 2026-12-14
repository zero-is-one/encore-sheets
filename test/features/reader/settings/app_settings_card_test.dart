import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/search/recent_searches.dart';
import 'package:encore_sheets/features/reader/settings/app_settings_card.dart';
import 'package:encore_sheets/features/reader/settings/setting_entries.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(WidgetTester tester, {SettingEntry? open}) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: AppSettingsCard(open: open, onClose: () {}),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Display has the reader control switches', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final p = ReaderPrefs.shared;
    final before = p.alwaysShowSeek;
    addTearDown(() => p.alwaysShowSeek = before);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Stack(
            children: [Positioned.fill(child: AppSettingsCard(onClose: () {}))],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Display'));
    await tester.pump();
    expect(find.text('Controls'), findsNothing);
    expect(find.text('Auto-hide controls on open'), findsOneWidget);
    await tester.tap(find.text('Always show seek bar'));
    await tester.pump();
    expect(p.alwaysShowSeek, !before);
  });

  testWidgets('opened at a setting: its category, and its page', (
    tester,
  ) async {
    await _pump(tester, open: SettingEntry.theme);
    // The Theme page, with a way back to Display.
    expect(find.text('Display'), findsWidgets);
    expect(find.text('Always show seek bar'), findsNothing);
    expect(find.text('Graphite'), findsOneWidget);
  });

  testWidgets('opened at a choice: the rows of its category', (tester) async {
    await _pump(tester, open: SettingEntry.pageAlign);
    expect(find.text('Always show seek bar'), findsOneWidget);
  });

  testWidgets('Display › Paper steps through its tones', (tester) async {
    addTearDown(DisplayModes.reset);
    await _pump(tester, open: SettingEntry.paper);
    expect(find.text('White'), findsOneWidget);
    await tester.tap(find.text('Paper'));
    await tester.pump();
    expect(DisplayModes.live.paper, Paper.sepia);
    expect(find.text('Sepia'), findsOneWidget);
  });

  testWidgets('Display › Display modes lists the built-in modes', (
    tester,
  ) async {
    addTearDown(DisplayModes.reset);
    await _pump(tester, open: SettingEntry.displayModes);
    expect(find.text('Big screen'), findsOneWidget);
    expect(find.text('Landscape'), findsOneWidget);
    expect(find.text('Portrait'), findsOneWidget);
    await tester.tap(find.text('New mode'));
    await tester.pumpAndSettle();
    expect(DisplayModes.all.first.name, 'My mode');
    expect(find.text('TURNS ON'), findsOneWidget);
  });

  testWidgets('a setting used here joins the search recents', (tester) async {
    RecentSearches.shared.clear();
    await _pump(tester, open: SettingEntry.zoomOut);
    final zoom = find.text('Zoom out past fit');
    await tester.tap(zoom);
    await tester.tap(zoom);
    await tester.pump();
    expect(RecentSearches.shared.picks, const [
      RecentPick.setting(SettingEntry.zoomOut),
    ]);
  });

  testWidgets('Search clears the recent search history', (tester) async {
    RecentSearches.shared
      ..clear()
      ..add('nocturne')
      ..openedSetlist('gig');
    addTearDown(RecentSearches.shared.clear);
    await _pump(tester, open: SettingEntry.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear recent search history'));
    await tester.pump();
    expect(RecentSearches.shared.isEmpty, isTrue);
    expect(find.text('Empty'), findsOneWidget);
  });
}
