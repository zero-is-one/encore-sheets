import 'package:encore_sheets/core/widgets/choice_menu.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/search/recent_searches.dart';
import 'package:encore_sheets/features/reader/settings/app_settings_card.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/settings/pages/display_mode_page.dart';
import 'package:encore_sheets/features/reader/settings/pages/display_modes_page.dart';
import 'package:encore_sheets/features/reader/settings/pages/language_page.dart';
import 'package:encore_sheets/features/reader/settings/setting_entries.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  SettingEntry? open,
  Size size = const Size(1200, 1600),
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      locale: locale,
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

  group('a display mode page, after a change in another window', () {
    late DisplayMode mine;

    /// The modes as another window sends them: new ones, [change]d.
    void received(void Function() change) {
      final saved = DisplayModes.toJson();
      DisplayModes.fromJson(saved);
      change();
      DisplayModes.changed.value++;
    }

    Future<void> open(WidgetTester tester) async {
      DisplayModes.reset();
      addTearDown(DisplayModes.reset);
      mine = DisplayModes.add('Gigs', DisplayModes.all.first);
      await _pump(tester, open: SettingEntry.displayModes);
      await tester.pump();
      await tester.tap(find.text('Gigs'));
      await tester.pumpAndSettle();
      expect(find.byType(DisplayModePage), findsOneWidget);
    }

    DisplayMode? now() => DisplayModes.byUid(mine.uid);

    testWidgets('it still changes the mode', (tester) async {
      await open(tester);
      received(() => now()!.name = 'Concerts');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'Concerts'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Stage ');
      await tester.pumpAndSettle();
      expect(now()!.name, 'Stage');
      expect(find.widgetWithText(TextField, 'Stage '), findsOneWidget);
      expect(find.text('Stage'), findsWidgets);
      await tester.ensureVisible(find.text('Delete'));
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(now(), isNull);
      expect(find.byType(DisplayModePage), findsNothing);
      expect(find.byType(DisplayModesPage), findsOneWidget);
    });

    testWidgets('a name left empty stays the one before', (tester) async {
      await open(tester);
      for (final typed in ['G', '']) {
        await tester.enterText(find.byType(TextField), typed);
      }
      await tester.pumpAndSettle();
      expect(now()!.name, 'Gigs');
      expect(find.widgetWithText(TextField, ''), findsOneWidget);
    });

    testWidgets('it closes when the mode was deleted', (tester) async {
      await open(tester);
      received(() => DisplayModes.remove(now()!));
      await tester.pumpAndSettle();
      expect(find.byType(DisplayModePage), findsNothing);
      expect(find.byType(DisplayModesPage), findsOneWidget);
    });
  });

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

  testWidgets("a page's title follows the language", (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final locale = ValueNotifier(const Locale('en'));
    addTearDown(locale.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: locale,
        builder: (_, l, _) => LocalizedApp(
          locale: l,
          home: Scaffold(
            body: AppSettingsCard(open: SettingEntry.language, onClose: () {}),
          ),
        ),
      ),
    );
    expect(find.text('Language'), findsWidgets);
    locale.value = const Locale('de');
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsNothing);
    expect(find.text('Sprache'), findsWidgets);
    // Closed, it stays closed in another language.
    await tester.tap(find.text('Allgemein').last);
    await tester.pumpAndSettle();
    expect(find.byType(LanguagePage), findsNothing);
    locale.value = const Locale('en');
    await tester.pumpAndSettle();
    expect(find.byType(LanguagePage), findsNothing);
  });

  testWidgets('opened at a choice: the rows of its category', (tester) async {
    await _pump(tester, open: SettingEntry.pageAlign);
    expect(find.text('Always show seek bar'), findsOneWidget);
  });

  testWidgets('Display › Paper picks its tone from a menu', (tester) async {
    addTearDown(DisplayModes.reset);
    RecentSearches.shared.clear();
    await _pump(tester, open: SettingEntry.paper);
    expect(find.text('White'), findsOneWidget);
    await tester.tap(find.text('Paper'));
    await tester.pumpAndSettle();
    // Opening it changes nothing.
    expect(DisplayModes.live.paper, Paper.white);
    expect(find.text('Sepia'), findsOneWidget);
    expect(find.text('Light notes on a dark page'), findsOneWidget);
    await tester.tap(find.text('Night'));
    await tester.pumpAndSettle();
    expect(DisplayModes.live.paper, Paper.night);
    expect(find.text('Night'), findsOneWidget);
    expect(find.text('Sepia'), findsNothing);
    expect(
      RecentSearches.shared.picks.first,
      const RecentPick.setting(SettingEntry.paper),
    );
  });

  testWidgets('Escape or a tap outside leaves a choice as it was', (
    tester,
  ) async {
    final g = GeneralSettings.shared..reset();
    RecentSearches.shared.clear();
    await _pump(tester, open: SettingEntry.transitions);
    for (final close in [
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.tapAt(const Offset(5, 5)),
    ]) {
      await tester.tap(find.text('Page transitions'));
      await tester.pumpAndSettle();
      expect(find.text('Curl'), findsOneWidget);
      await close();
      await tester.pumpAndSettle();
      expect(find.text('Curl'), findsNothing);
      expect(find.text('Page transitions'), findsOneWidget);
      expect(g.transition, PageTransition.slide);
    }
    expect(RecentSearches.shared.picks, isEmpty);
  });

  testWidgets('a choice works by keyboard', (tester) async {
    final g = GeneralSettings.shared..reset();
    addTearDown(g.reset);
    await _pump(tester, open: SettingEntry.transitions);
    Focus.of(tester.element(find.text('Page transitions'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(g.transition, PageTransition.fade);
  });

  testWidgets('screen readers hear a menu button and the choice in use', (
    tester,
  ) async {
    GeneralSettings.shared.reset();
    final semantics = tester.ensureSemantics();
    await _pump(tester, open: SettingEntry.transitions);
    expect(
      tester.getSemantics(find.text('Page transitions')),
      isSemantics(
        label: 'Page transitions\nSlide',
        isButton: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.text('Page transitions'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('The next page pushes in')),
      isSemantics(
        label: 'Slide\nThe next page pushes in',
        isSelected: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  for (final locale in const [Locale('en'), Locale('ar')]) {
    testWidgets('the menu stays on a narrow screen with large text ($locale)', (
      tester,
    ) async {
      GeneralSettings.shared.reset();
      const screen = Size(340, 420);
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        tester,
        open: SettingEntry.flipScores,
        size: screen,
        locale: locale,
      );
      final row = find.byIcon(SettingEntry.flipScores.icon).last;
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      final items = find.byType(PopupMenuItem<MenuChoice>);
      expect(items, findsNWidgets(3));
      for (final e in items.evaluate()) {
        final r = tester.getRect(find.byWidget(e.widget));
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(screen.width));
      }
      await tester.ensureVisible(items.last);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(items.last).bottom,
        lessThanOrEqualTo(screen.height),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Display › Display modes lists the built-in modes', (
    tester,
  ) async {
    addTearDown(DisplayModes.reset);
    await _pump(tester, open: SettingEntry.displayModes);
    // Tests run as Android: a tablet has no Big screen.
    expect(find.text('Big screen'), findsNothing);
    expect(find.text('Landscape'), findsOneWidget);
    expect(find.text('Portrait'), findsOneWidget);
    await tester.tap(find.text('New mode'));
    await tester.pumpAndSettle();
    expect(DisplayModes.all.first.name, 'My mode');
    expect(find.text('TURNS ON'), findsOneWidget);
    expect(find.text('On a big screen'), findsNothing);
  });

  testWidgets(
    'Display modes has Big screen on a computer',
    (tester) async {
      addTearDown(DisplayModes.reset);
      await _pump(tester, open: SettingEntry.displayModes);
      expect(find.text('Big screen'), findsOneWidget);
      await tester.tap(find.text('New mode'));
      await tester.pumpAndSettle();
      expect(find.text('On a big screen'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    }),
  );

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

  testWidgets('Settings › Support scrolls inside the pane', (tester) async {
    // A short window: Support is taller than the pane.
    await _pump(tester, size: const Size(1200, 700));
    await tester.tap(find.text('Support'));
    await tester.pump();
    expect(find.text('User guide'), findsOneWidget);
    // The pane's own scroller (the nearest one), not the card's.
    final website = find.text('Website');
    final pane = find
        .ancestor(of: website, matching: find.byType(Scrollable))
        .first;
    final before = tester.getTopLeft(find.text('User guide')).dy;
    await tester.scrollUntilVisible(website, 100, scrollable: pane);
    expect(tester.getTopLeft(find.text('User guide')).dy, lessThan(before));
    // The Settings sidebar stays put.
    expect(find.text('General'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
