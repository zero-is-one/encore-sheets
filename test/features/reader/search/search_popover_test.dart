import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/db/search_db.dart';
import 'package:encore_sheets/core/widgets/choice_menu.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/search/recent_searches.dart';
import 'package:encore_sheets/features/reader/search/search_parts.dart';
import 'package:encore_sheets/features/reader/search/search_popover.dart';
import 'package:encore_sheets/features/reader/search/search_results.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/settings/setting_entries.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// What the popover asked the reader to open.
final _tools = <ReaderTool>[];
final _settings = <SettingEntry>[];

Future<void> _pump(
  WidgetTester tester,
  Size size, {
  Future<List<PageHit>> Function(String)? searchPages,
}) async {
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
            searchPages: searchPages,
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

  testWidgets('picking the open score fills a new tab', (tester) async {
    final score = Library.shared.scores.first;
    final tabs = ReaderTabs.shared
      ..reset()
      ..add(score, blank: true);
    addTearDown(tabs.reset);
    await _pump(tester, const Size(1280, 800));
    await _type(tester, score.title);
    expect(tabs.current!.blank, isTrue);
    await tester.tap(_row(score.title).first);
    await tester.pumpAndSettle();
    expect(tabs.current!.blank, isFalse);
  });

  testWidgets('wide, nothing typed: pills, then scores beside setlists', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 800));
    // No tabs, and no "All" link.
    expect(find.text('All'), findsNothing);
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

  testWidgets('recent setlists: only those opened lately', (tester) async {
    final setlists = Library.shared.visibleSetlists;
    final opened = setlists.firstWhere((l) => !l.active);
    final never = setlists.lastWhere((l) => !l.active && l != opened);
    RecentSearches.shared.openedSetlist(opened.id);
    await _pump(tester, const Size(1280, 800));
    expect(_row(opened.name), findsOneWidget);
    expect(_row(never.name), findsNothing);
  });

  testWidgets('typing lists the best match first', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await _type(tester, 'elise');
    expect(find.text('BEST MATCH'), findsOneWidget);
    expect(find.text('Für Elise'), findsOneWidget);
    expect(find.text('Minuet in G Major'), findsNothing);
  });

  testWidgets('a tool opens as from the Tools menu', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await _type(tester, 'rearr');
    await tester.tap(_row('Rearrange'));
    expect(_tools, [ReaderTool.rearrange]);
    // The search is kept.
    expect(RecentSearches.shared.queries.first, 'rearr');
    // And the tool joins the pills.
    expect(
      RecentSearches.shared.picks.first,
      const RecentPick.tool(ReaderTool.rearrange),
    );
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
    // a choice, which offers its values.
    expect(find.text('Curl'), findsOneWidget);
    expect(GeneralSettings.shared.transition, PageTransition.slide);
    await tester.tap(find.text('Fade'));
    await tester.pumpAndSettle();
    expect(GeneralSettings.shared.transition, PageTransition.fade);
    expect(_settings, isEmpty);
    // Back in the field.
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets('a choice opens its menu at its row, and then at its pill', (
    tester,
  ) async {
    addTearDown(GeneralSettings.shared.reset);
    await _pump(tester, const Size(1280, 800));
    await _type(tester, 'variable');
    final row = tester.getRect(_row('Variable width'));
    await tester.tap(_row('Variable width'));
    await tester.pumpAndSettle();
    final menu = find.byType(PopupMenuItem<MenuChoice>);
    expect(menu, findsNWidgets(4));
    expect(tester.getRect(menu.first).right, closeTo(row.right, 1));
    // Dismissed: nothing changed, and it isn't a recent.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(GeneralSettings.shared.variableWidth, VariableWidth.medium);
    expect(
      RecentSearches.shared.picks,
      isNot(contains(const RecentPick.setting(SettingEntry.variableWidth))),
    );
    await tester.tap(_row('Variable width'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();
    expect(GeneralSettings.shared.variableWidth, VariableWidth.high);
    expect(find.text('High'), findsOneWidget);

    await _type(tester, '');
    await tester.tap(find.text('Variable width'));
    await tester.pumpAndSettle();
    expect(tester.getRect(menu.first).left, greaterThanOrEqualTo(0));
    await tester.tap(find.text('Low'));
    await tester.pumpAndSettle();
    expect(GeneralSettings.shared.variableWidth, VariableWidth.low);
    expect(_settings, isEmpty);
  });

  testWidgets('late page hits keep the keyboard pick and clear on typing', (
    tester,
  ) async {
    final score = Library.shared.scores.first;
    await _pump(
      tester,
      const Size(1280, 800),
      searchPages: (q) async => [(scoreId: score.id, page: 0, snippet: q)],
    );
    await tester.enterText(find.byType(TextField), 'page');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    final rows = tester.widgetList<SearchItemRow>(find.byType(SearchItemRow));
    expect(rows.any((r) => r.item.hit != null), isTrue);
    expect(
      rows.singleWhere((r) => r.selected).item.setting,
      SettingEntry.transitions,
    );
    await tester.enterText(find.byType(TextField), 'unrelated');
    await tester.pump();
    expect(find.byType(SearchItemRow), findsNothing);
    await _type(tester, '');
  });

  testWidgets('page hits follow the current library and Trash', (tester) async {
    final lib = Library.shared;
    final score = lib.scores.first;
    await _pump(
      tester,
      const Size(390, 844),
      searchPages: (q) async => [(scoreId: score.id, page: 0, snippet: q)],
    );
    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.byType(SearchItemRow), findsOneWidget);
    lib.addLibrary('Empty');
    await tester.pumpAndSettle();
    expect(find.byType(SearchItemRow), findsNothing);
    lib.switchLibrary('');
    await tester.pumpAndSettle();
    expect(find.byType(SearchItemRow), findsOneWidget);
    lib.trashScores([score.id]);
    await tester.pumpAndSettle();
    expect(find.byType(SearchItemRow), findsNothing);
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

  testWidgets('what the user wrote is listed under Your notes', (tester) async {
    final score = Library.shared.visibleScores[3];
    ScoreInk.of(score.id).add(
      2,
      const InkItem(
        kind: InkKind.text,
        layer: 0,
        color: Color(0xFF111111),
        width: 8,
        points: [Offset(0.5, 0.5)],
        text: 'Watch the conductor',
      ),
    );
    addTearDown(ScoreInk.clearCache);
    await _pump(tester, const Size(1280, 800));
    await _type(tester, 'conduct');
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('YOUR NOTES'), findsOneWidget);
    expect(
      find.text('Watch the conductor', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Typed in ${score.title} · Page 3'), findsOneWidget);
  });

  testWidgets('the hint is short on an upright phone only', (tester) async {
    const long = 'Search scores, setlists, tools, settings';
    await _pump(tester, const Size(360, 740));
    expect(find.text('Search'), findsOneWidget);
    expect(find.text(long), findsNothing);
    await _pump(tester, const Size(744, 1133));
    expect(find.text(long), findsOneWidget);
  });
}
