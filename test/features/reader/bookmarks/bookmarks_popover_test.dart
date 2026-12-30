import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/core/widgets/color_parts.dart';
import 'package:encore_sheets/core/widgets/kept_popover.dart';
import 'package:encore_sheets/features/reader/annotation/color/color_picker.dart';
import 'package:encore_sheets/features/reader/annotation/color/color_views.dart';
import 'package:encore_sheets/features/reader/bookmarks/bookmark_index.dart';
import 'package:encore_sheets/features/reader/bookmarks/bookmarks_popover.dart';
import 'package:encore_sheets/features/reader/browse/score_index_rail.dart';
import 'package:encore_sheets/features/reader/marks/bookmark_editor.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';

/// A PDF of [count] pages, for the popover's page count.
class _Doc extends Fake implements PdfDocument {
  _Doc(int count) : pages = List.generate(count, (_) => _Page());
  @override
  final List<PdfPage> pages;
}

class _Page extends Fake implements PdfPage {}

var _nextId = -100;

Future<List<int>> _pump(
  WidgetTester tester,
  List<Bookmark> bookmarks, {
  int page = 0,
  int id = 0,
  Size size = const Size(1194, 834),
  double text = 1,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final marks = ScoreMarks.empty(id)..bookmarks.addAll(bookmarks);
  final went = <int>[];
  await tester.pumpWidget(
    LocalizedApp(
      locale: locale,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: Scaffold(
        body: Stack(
          children: [
            PositionedDirectional(
              end: size.width < 600 ? 12 : 96,
              top: 66,
              child: BookmarksPopover(
                marks: marks,
                document: _Doc(240),
                page: page,
                top: 66,
                onGoTo: went.add,
              ),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
  return went;
}

Bookmark _b(String title, int start, [int? end]) => Bookmark(
  title: title,
  start: start,
  end: end,
  color: const Color(0xFFF5B841),
);

List<Bookmark> _songbook() => [
  for (final (i, t) in [
    'Shenandoah', 'Amazing Grace', 'Danny Boy', 'Greensleeves', //
    'Loch Lomond', 'Red River Valley', 'Simple Gifts', 'Wayfaring Stranger',
    'Aura Lee', 'Barbara Allen', 'Camptown Races', 'Clementine',
    'Down in the Valley', 'Home on the Range', 'John Henry', 'Juanita',
    'Molly Malone', 'My Bonnie', 'Oh! Susanna', 'Scarborough Fair',
    'Skip to My Lou', 'The Water Is Wide', 'Yankee Doodle', 'Cindy',
    'Careless Love', 'Buffalo Gals', 'Old Joe Clark', 'Midnight Special',
  ].indexed)
    _b(t, 2 + i * 3, 3 + i * 3),
];

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('lists by page, lights where you are, goes there', (
    tester,
  ) async {
    final went = await _pump(
      tester,
      [_b('Rondo', 18, 23), _b('Exposition', 0, 3), _b('Development', 4, 7)],
      page: 5,
      id: _nextId--,
    );
    final y = [
      for (final t in ['Exposition', 'Development', 'Rondo'])
        tester.getTopLeft(find.text(t)).dy,
    ];
    expect(y, orderedEquals([...y]..sort()));
    expect(find.text('You’re here'), findsOneWidget);
    await tester.tap(find.text('Rondo'));
    expect(went, [18]);
  });

  testWidgets('a search stays in its field as the popover gets wide', (
    tester,
  ) async {
    final id = _nextId--;
    final all = _songbook();
    await _pump(tester, all.take(BookmarksPopover.wideFrom).toList(), id: id);
    final narrow = tester.getSize(find.byType(BookmarksPopover)).width;
    await tester.enterText(find.byType(TextField), 'dan');
    await tester.pump();
    await _pump(tester, all, id: id);
    expect(
      tester.getSize(find.byType(BookmarksPopover)).width,
      greaterThan(narrow),
    );
    expect(find.widgetWithText(TextField, 'dan'), findsOneWidget);
    expect(find.text('Shenandoah'), findsNothing);
  });

  testWidgets('search finds titles, and a number goes to its page', (
    tester,
  ) async {
    final went = await _pump(tester, [
      _b('Exposition', 0, 3),
      _b('Development', 4, 7),
    ], id: _nextId--);
    await tester.enterText(find.byType(TextField), 'dev');
    await tester.pump();
    expect(find.text('Exposition'), findsNothing);
    expect(find.textContaining('Dev'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '6');
    await tester.pump();
    expect(find.text('Go to page 6'), findsOneWidget);
    expect(find.text('In Development'), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(went, [5]);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('No bookmark matches “zzz”'), findsOneWidget);
  });

  testWidgets('after the editor, the search is empty and lists them all', (
    tester,
  ) async {
    await _pump(tester, [
      _b('Exposition', 0, 3),
      _b('Development', 4, 7),
    ], id: _nextId--);
    for (final open in [
      find.byIcon(TablerIcons.dots),
      find.text('Bookmark this page'),
    ]) {
      await tester.enterText(find.byType(TextField), 'dev');
      await tester.pump();
      expect(find.text('Exposition'), findsNothing);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(find.byType(BookmarkEditor), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('dev'), findsNothing);
      expect(find.text('Exposition'), findsOneWidget);
    }
  });

  testWidgets('a title being typed is kept when the app closes', (
    tester,
  ) async {
    final b = _b('Exposition', 0, 3);
    await _pump(tester, [b], id: _nextId--);
    await tester.tap(find.byIcon(TablerIcons.dots));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'First theme');
    await UnsavedWork.saveAll();
    expect(b.title, 'First theme');
    await tester.pumpAndSettle();
    expect(find.byType(BookmarkEditor), findsNothing);
  });

  testWidgets('a title being typed is kept when the app is hidden, and the '
      'editor stays', (tester) async {
    final id = _nextId--;
    final b = _b('Exposition', 0, 3);
    final saved = <String>[];
    ScoreMarks.relay = (marks, {songbook}) =>
        saved.add(marks.bookmarks.single.title);
    addTearDown(() => ScoreMarks.relay = null);
    await _pump(tester, [b], id: id);
    await tester.tap(find.byIcon(TablerIcons.dots));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'First theme');
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    expect(saved, ['First theme']);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(find.byType(BookmarkEditor), findsOneWidget);

    // Changed back after that, it's saved as it is now.
    await tester.enterText(find.byType(TextField), 'Exposition');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(saved, ['First theme', 'Exposition']);
  });

  testWidgets('a songbook is a wide index; title sort adds the rail', (
    tester,
  ) async {
    final id = _nextId--;
    final songs = _songbook();
    BookmarkBrowse.of(id).opened(songs[5]);
    await _pump(tester, songs, id: id);
    expect(tester.takeException(), isNull);
    expect(find.text('RECENTLY OPENED'), findsOneWidget);
    expect(find.text('28 bookmarks'), findsOneWidget);
    expect(find.byType(ScoreIndexRail), findsNothing);

    await tester.tap(find.byTooltip('Sort by title'));
    await tester.pump();
    expect(BookmarkBrowse.of(id).sort, BookmarkSort.title);
    expect(find.byType(ScoreIndexRail), findsOneWidget);

    await tester.tap(find.byTooltip('Recently opened'));
    await tester.pump();
    expect(find.text('Red River Valley'), findsOneWidget);
    expect(find.text('Shenandoah'), findsNothing);
  });

  testWidgets('fits a portrait tablet; Import opens its menu', (tester) async {
    await _pump(
      tester,
      _songbook(),
      id: _nextId--,
      size: const Size(834, 1194),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Import'));
    await tester.pumpAndSettle();
    expect(find.text('Import from PDF outline…'), findsOneWidget);
  });

  testWidgets('editing a bookmark, its color opens in a popup', (tester) async {
    final b = _b('Rondo', 18, 23);
    await _pump(tester, [b], id: _nextId--);
    await tester.tap(find.byIcon(TablerIcons.dots));
    await tester.pumpAndSettle();
    if (find.byType(BookmarkEditor).evaluate().isEmpty) {
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
    }
    final at = tester.getRect(find.byType(BookmarkEditor));
    await tester.tap(find.byTooltip('More colors'));
    await tester.pump();
    final picked = ColorGrid.colors[20];
    await tester.tap(find.bySemanticsLabel('#${hexOf(picked)}'));
    await tester.pump();
    expect(b.color, picked);
    // Nothing to pick from the page here.
    expect(find.byTooltip('Pick from page'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(ColorPicker), findsNothing);
    expect(tester.getRect(find.byType(BookmarkEditor)), at);
  });

  testWidgets('changes to a bookmark are saved however the popover shuts', (
    tester,
  ) async {
    Library.shared = Library.sample();
    ScoreMarks.clearCache();
    final marks = ScoreMarks.of(Library.shared.scores.first.id);
    final b = _b('Rondo', 3);
    marks.bookmarks
      ..clear()
      ..add(b);
    var saves = 0;
    marks.addListener(() => saves++);
    Future<void> show({required bool shown}) async {
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: KeptPopover(
              shown: shown,
              opens: 1,
              child: BookmarksPopover(
                marks: marks,
                document: _Doc(240),
                page: 0,
                top: 66,
                onGoTo: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> edit(String title) async {
      await show(shown: true);
      await tester.tap(find.byIcon(TablerIcons.dots).first);
      await tester.pump();
      expect(find.byType(BookmarkEditor), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(BookmarkEditor),
          matching: find.byType(TextField),
        ),
        title,
      );
    }

    // Shut, but kept built.
    await edit('Finale');
    await show(shown: false);
    expect((b.title, saves), ('Finale', 1));
    expect(find.byType(BookmarkEditor, skipOffstage: false), findsNothing);
    // Gone, with the score left.
    await edit('Coda');
    await tester.pumpWidget(const SizedBox());
    expect((b.title, saves), ('Coda', 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('opened again, it lists the bookmarks from the open page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1194, 834);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final marks = ScoreMarks.empty(_nextId--)..bookmarks.addAll(_songbook());
    final document = _Doc(240);
    var opens = 1;
    Future<void> show(int page, {bool shown = true}) async {
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: KeptPopover(
              shown: shown,
              opens: opens,
              child: BookmarksPopover(
                marks: marks,
                document: document,
                page: page,
                top: 66,
                onGoTo: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(2);
    expect(find.text('Midnight Special'), findsNothing);
    // Its editor is left open, nothing changed.
    await tester.tap(find.byIcon(TablerIcons.dots).first);
    await tester.pump();
    expect(find.byType(BookmarkEditor), findsOneWidget);
    await show(2, shown: false);
    opens++;
    await show(83);
    expect(find.byType(BookmarkEditor), findsNothing);
    expect(find.text('Midnight Special'), findsOneWidget);
    expect(find.text('Shenandoah'), findsNothing);
  });

  testWidgets('fills an upright phone, with a short search hint', (
    tester,
  ) async {
    await _pump(tester, _songbook(), id: _nextId--, size: const Size(360, 740));
    expect(tester.takeException(), isNull);
    final panel = tester.getRect(find.byType(BookmarksPopover));
    expect((panel.left, panel.right), (12, 348));
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('28 bookmarks'), findsOneWidget);
    // Its editor too.
    await tester.tap(find.byIcon(TablerIcons.dots).first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(BookmarksPopover)).width, 336);
  });

  testWidgets('a tablet keeps the narrow popover', (tester) async {
    await _pump(
      tester,
      [_b('Rondo', 1)],
      id: _nextId--,
      size: const Size(744, 1133),
    );
    expect(tester.getSize(find.byType(BookmarksPopover)).width, 340);
    expect(find.text('Title, composer or page'), findsOneWidget);
  });

  for (final (language, size) in const [
    ('hu', Size(320, 640)),
    ('ar', Size(320, 640)),
    ('fi', Size(640, 320)),
  ]) {
    testWidgets('the buttons fit ${size.width} wide in $language', (
      tester,
    ) async {
      await _pump(
        tester,
        [_b('Rondo', 1)],
        id: _nextId--,
        size: size,
        text: 1.3,
        locale: Locale(language),
      );
      expect(tester.takeException(), isNull);
      final panel = tester.getRect(find.byType(BookmarksPopover));
      final import = tester.getRect(find.byIcon(TablerIcons.file_import));
      final add = tester.getRect(find.byIcon(TablerIcons.bookmark_plus));
      expect(panel.contains(import.center), isTrue);
      expect(panel.contains(add.center), isTrue);
    });
  }
}
