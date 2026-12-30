import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/add_to_setlist_menu.dart';
import 'package:encore_sheets/features/reader/browse/browse_models.dart';
import 'package:encore_sheets/features/reader/browse/score_list_row.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:encore_sheets/features/reader/browse/select_check.dart';
import 'package:encore_sheets/features/reader/browse/setlist_list_row.dart';
import 'package:encore_sheets/features/reader/browse/setlists_popover.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _phone = Size(360, 740);
const _tablet = Size(768, 1024);

Future<void> _pump(
  WidgetTester tester,
  Widget child,
  Size size, {
  double text = 1,
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
            PositionedDirectional(start: 12, end: 0, top: 60, child: child),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _scores() => ScoresPopover(
  current: sampleScores.first,
  top: 60,
  onDismiss: () {},
  onEditMetadata: (_) {},
);

Widget _setlists() => SetlistsPopover(setlist: null, top: 60, onDismiss: () {});

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Library.shared = Library.sample();
    SetlistBrowse.shared
      ..sortBy(SetlistSort.name)
      ..open.clear();
  });

  testWidgets('phone: one icon sorts Scores, both ways', (tester) async {
    await _pump(tester, _scores(), _phone);
    expect(tester.takeException(), isNull);
    final view = ScoreBrowse.of(Library.shared.current);
    final (sort, ascending) = (view.sort, view.ascending);
    addTearDown(() {
      view
        ..sort = sort
        ..ascending = ascending;
    });
    expect(find.byTooltip('Ascending'), findsNothing);
    await _tap(tester, find.byIcon(TablerIcons.arrows_sort));
    await _tap(tester, find.text('Composer'));
    expect(view.sort, ScoreSort.composer);
    await _tap(tester, find.byIcon(TablerIcons.arrows_sort));
    await _tap(tester, find.text('Descending'));
    expect(view.ascending, isFalse);
  });

  testWidgets('phone: Select is in the ⋯ menu', (tester) async {
    await _pump(tester, _scores(), _phone);
    expect(find.byTooltip('Select'), findsNothing);
    await _tap(tester, find.byTooltip('More').first);
    await _tap(tester, find.text('Select'));
    expect(find.byType(SelectCheck), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone: the composer goes under the title', (tester) async {
    await _pump(tester, _scores(), _phone);
    final row = find.byType(ScoreListRow).first;
    final texts = find.descendant(of: row, matching: find.byType(Text));
    final score = tester.widget<ScoreListRow>(row).score;
    final title = find.descendant(of: row, matching: find.text(score.title));
    expect(texts, findsAtLeast(2));
    expect(
      tester
          .getTopLeft(
            find.descendant(of: row, matching: find.text(score.composer)),
          )
          .dy,
      greaterThanOrEqualTo(tester.getBottomLeft(title).dy),
    );
  });

  testWidgets('phone: the count goes under a setlist’s name', (tester) async {
    await _pump(tester, _setlists(), _phone);
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('New setlist'), findsOneWidget);
    final l = Library.shared.visibleSetlists.first;
    final name = find.text(l.name);
    final row = find.ancestor(of: name, matching: find.byType(SetlistListRow));
    final count = find.descendant(
      of: row,
      matching: find.textContaining('${l.count} score'),
    );
    expect(
      tester.getTopLeft(count).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(name).dy),
    );
  });

  testWidgets('a tablet keeps the dropdown, Select and one line rows', (
    tester,
  ) async {
    for (final child in [_scores(), _setlists()]) {
      await _pump(tester, child, _tablet);
      expect(find.byIcon(TablerIcons.arrows_sort), findsNothing);
      expect(find.byTooltip('Select'), findsOneWidget);
    }
    final l = Library.shared.visibleSetlists.first;
    final name = find.text(l.name);
    final row = find.ancestor(of: name, matching: find.byType(SetlistListRow));
    expect(tester.widget<SetlistListRow>(row).stacked, isFalse);
  });

  for (final size in const [Size(320, 640), Size(640, 320)]) {
    for (final (what, child) in [
      ('Scores', _scores()),
      ('Setlists', _setlists()),
      (
        'Add to setlist',
        Builder(
          builder: (context) => AddToSetlistMenu(
            scoreIds: [sampleScores.first.id],
            size: Size(size.width < 600 ? size.width - 24 : 420, 240),
            onDone: () {},
            onBack: () {},
          ),
        ),
      ),
    ]) {
      testWidgets('$what fits ${size.width} × ${size.height}, large text', (
        tester,
      ) async {
        await _pump(tester, child, size, text: 1.3, locale: const Locale('tr'));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
