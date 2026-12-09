import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/search/recent_searches.dart';
import 'package:encore_sheets/features/reader/search/search_parts.dart';
import 'package:encore_sheets/features/reader/search/search_popover.dart';
import 'package:encore_sheets/features/reader/search/search_results.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/settings/setting_entries.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// What the popover asked the reader to open.
final _tools = <ReaderTool>[];
final _settings = <SettingEntry>[];

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        // As in the reader: the keyboard isn't taken out of the body, and
        // the reader holds focus for its keys and pedals.
        resizeToAvoidBottomInset: false,
        body: Focus(
          autofocus: true,
          child: SearchPopover(
            current: Library.shared.scores.first,
            setlist: null,
            onDismiss: () {},
            onTool: _tools.add,
            onSetting: _settings.add,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pumpAndSettle();
}

/// The row titled [title].
Finder _row(String title) =>
    find.ancestor(of: find.text(title), matching: find.byType(SearchItemRow));

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Library.shared = Library.sample();
    GeneralSettings.shared.reset();
    ReaderMemory.lastPage.clear();
    _tools.clear();
    _settings.clear();
    RecentSearches.shared
      ..clear()
      ..setHeight(null)
      ..add('nocturne')
      ..used(const RecentPick.tool(ReaderTool.crop));
  });

  testWidgets('wide, nothing typed: pills, then scores beside setlists', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 800));
    for (final tab in ['All', 'Scores', 'Setlists', 'Tools', 'Settings']) {
      // "All" is also the link to every setlist.
      expect(find.text(tab), findsWidgets);
    }
    expect(find.text('nocturne'), findsOneWidget);
    expect(find.text('Crop'), findsOneWidget);
    final scores = tester.getTopLeft(find.text('RECENT SCORES'));
    final setlists = tester.getTopLeft(find.text('RECENT SETLISTS'));
    expect(setlists.dy, scores.dy);
    expect(setlists.dx, greaterThan(scores.dx));
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets('narrow: setlists under the scores', (tester) async {
    await _pump(tester, const Size(390, 844));
    final scores = tester.getTopLeft(find.text('RECENT SCORES'));
    final setlists = tester.getTopLeft(find.text('RECENT SETLISTS'));
    expect(setlists.dy, greaterThan(scores.dy));
  });

  testWidgets('recent setlists: those opened lately, then All for the rest', (
    tester,
  ) async {
    final setlists = Library.shared.visibleSetlists;
    final opened = setlists.firstWhere((l) => !l.active);
    final never = setlists.lastWhere((l) => !l.active && l != opened);
    RecentSearches.shared.openedSetlist(opened.id);
    await _pump(tester, const Size(1280, 800));
    expect(_row(opened.name), findsOneWidget);
    expect(_row(never.name), findsNothing);
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();
    expect(_row(never.name), findsOneWidget);
  });

  testWidgets('typing lists the best match first, counts on the tabs', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 800));
    await _type(tester, 'elise');
    expect(find.text('BEST MATCH'), findsOneWidget);
    expect(find.text('Für Elise'), findsOneWidget);
    expect(find.text('Minuet in G Major'), findsNothing);
    expect(find.text('Scores 1', findRichText: true), findsOneWidget);
    expect(find.text('Setlists 0', findRichText: true), findsOneWidget);
  });

  testWidgets('a tab lists one kind', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    expect(_row('Share'), findsOneWidget);
    expect(find.text('RECENT SCORES'), findsNothing);
  });

  testWidgets('a tool opens as from the Tools menu', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await _type(tester, 'rearr');
    await tester.tap(_row('Rearrange'));
    expect(_tools, [ReaderTool.rearrange]);
    // The search is kept.
    expect(RecentSearches.shared.queries.first, 'rearr');
  });

  testWidgets('a switch flips in place and joins the pills', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await _type(tester, 'zoom');
    expect(GeneralSettings.shared.zoomOut, isFalse);
    await tester.tap(_row('Zoom out past fit'));
    await tester.pumpAndSettle();
    expect(GeneralSettings.shared.zoomOut, isTrue);
    expect(_settings, isEmpty);
    expect(
      RecentSearches.shared.picks.first,
      const RecentPick.setting(SettingEntry.zoomOut),
    );
  });

  testWidgets('any other setting opens Settings at it', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await _type(tester, 'theme');
    await tester.tap(_row('Theme'));
    expect(_settings, [SettingEntry.theme]);
  });

  testWidgets('Enter opens the best match; arrows move the tint', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 800));
    await _type(tester, 'page');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    // Best match: Page turners and shortcuts; one down: Page transitions,
    // a choice, which opens Settings.
    expect(_settings, [SettingEntry.transitions]);
  });

  testWidgets('a past search pill fills the field', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await tester.tap(find.text('nocturne'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'nocturne',
    );
  });

  testWidgets('pills that don\'t fit fold into +N, which shows them all', (
    tester,
  ) async {
    for (final t in ReaderTool.values.take(8)) {
      RecentSearches.shared.used(RecentPick.tool(t));
    }
    await _pump(tester, const Size(390, 844));
    final more = find.textContaining(RegExp(r'^\+\d+$'));
    expect(more, findsOneWidget);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(more, findsNothing);
    expect(find.text('nocturne'), findsOneWidget);
  });

  testWidgets('a score left part way shows its page; a bar past 3 pages', (
    tester,
  ) async {
    final scores = Library.shared.scores;
    final long = scores.firstWhere((s) => s.pages > progressBarPages);
    final short = scores.firstWhere((s) => s.pages == progressBarPages);
    ReaderMemory.lastPage
      ..[long.id] = 1
      ..[short.id] = 1;
    await _pump(tester, const Size(1280, 800));
    await tester.tap(find.text('Scores'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Page 2 of ${long.pages}'), findsOneWidget);
    expect(find.textContaining('Page 2 of ${short.pages}'), findsOneWidget);
    expect(
      find.descendant(
        of: _row(long.title),
        matching: find.byType(ScoreProgressBar),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _row(short.title),
        matching: find.byType(ScoreProgressBar),
      ),
      findsNothing,
    );
  });

  testWidgets('stops above the keyboard', (tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await _pump(tester, const Size(1280, 800));
    expect(
      tester.getRect(find.byType(SearchResults)).bottom,
      lessThanOrEqualTo(800 - 300),
    );
  });

  testWidgets('dragging the bottom edge resizes it and is remembered', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 800));
    final panel = find.byType(SizedBox).first;
    final before = tester.getSize(panel).height;
    final grip = tester.getRect(find.byType(SearchResults)).bottomCenter;
    await tester.dragFrom(grip + const Offset(0, 12), const Offset(0, -200));
    await tester.pumpAndSettle();
    final saved = RecentSearches.shared.height;
    expect(saved, isNotNull);
    expect(saved, lessThan(before));
  });
}
