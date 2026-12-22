import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/library/widgets/library_options.dart';
import 'package:encore_sheets/features/reader/browse/row_menu.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:encore_sheets/features/reader/browse/setlist_running_order.dart';
import 'package:encore_sheets/features/reader/browse/setlists_popover.dart';
import 'package:encore_sheets/features/reader/widgets/score_menus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// The items both menus share, in order.
const _shared = [
  'Edit details',
  'Add to setlist',
  'Duplicate',
  'Select multiple',
];

Future<void> _pumpSetlists(
  WidgetTester tester,
  Size size, {
  ValueChanged<Setlist>? onNewTab,
  ValueChanged<Setlist>? onNewWindow,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: SetlistsPopover(
          setlist: null,
          top: 0,
          onDismiss: () {},
          onEdit: (_) {},
          onShare: (_) {},
          onNewTab: onNewTab ?? (_) {},
          onNewWindow: onNewWindow,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpScores(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: ScoresPopover(
          current: sampleScores.first,
          top: 0,
          onDismiss: () {},
          onEditMetadata: (_) {},
          onNewTab: (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('a score and a setlist menu share the same items', (
    tester,
  ) async {
    await _pumpScores(tester, const Size(1200, 1000));
    await tester.longPress(find.text(sampleScores[1].title).first);
    // The wide menu's page is still loading: no settling.
    await tester.pump();
    for (final label in [..._shared, 'Open', 'Delete']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.byTooltip('Share…'), findsOneWidget);

    await _pumpSetlists(tester, const Size(1200, 1000));
    final setlist = Library.shared.visibleSetlists.first;
    await tester.longPress(find.text(setlist.name));
    await tester.pumpAndSettle();
    for (final label in [..._shared, 'Open', 'Delete']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.byTooltip('Share…'), findsOneWidget);
  });

  testWidgets('a wide menu is as tall as its items, not its full room', (
    tester,
  ) async {
    void check() {
      final menu = tester.getRect(find.byType(RowMenu));
      expect(menu.width, RowMenu.wideWidth);
      expect(menu.height, greaterThanOrEqualTo(RowMenu.wideMinHeight));
      expect(menu.height, lessThan(RowMenu.wideHeight - 40));
      // Delete sits on the bottom edge.
      final delete = tester.getRect(find.text('Delete'));
      expect(menu.bottom - delete.bottom, lessThan(30));
    }

    await _pumpScores(tester, const Size(1200, 1000));
    await tester.longPress(find.text(sampleScores[1].title).first);
    await tester.pump();
    check();

    await _pumpSetlists(tester, const Size(1200, 1000));
    final setlist = Library.shared.visibleSetlists.first;
    await tester.longPress(find.text(setlist.name));
    await tester.pumpAndSettle();
    check();
  });

  testWidgets('a setlist row\'s wide menu shows its running order; under '
      'Open, a new tab on the left and a new window on the right', (
    tester,
  ) async {
    Setlist? tab;
    Setlist? window;
    await _pumpSetlists(
      tester,
      const Size(1200, 1000),
      onNewTab: (l) => tab = l,
      onNewWindow: (l) => window = l,
    );
    final setlist = Library.shared.visibleSetlists.firstWhere(
      (l) => l.availableEntries.length > 1,
    );
    await tester.longPress(find.text(setlist.name));
    await tester.pumpAndSettle();
    expect(find.byType(SetlistRunningOrder), findsOneWidget);
    expect(find.textContaining('Open at'), findsNothing);
    expect(tester.getRect(find.byType(RowMenu)).width, RowMenu.wideWidth);

    final left = tester.getRect(find.text('Open in tab'));
    final right = tester.getRect(find.text('Open in window'));
    expect(left.top, right.top);
    expect(left.right, lessThan(right.left));
    expect(left.top, greaterThan(tester.getRect(find.text('Open')).bottom));
    expect(
      left.bottom,
      lessThan(tester.getRect(find.text('Edit details')).top),
    );
    await tester.tap(find.text('Open in window'));
    await tester.pumpAndSettle();
    expect(window?.id, setlist.id);
    expect(tab, isNull);
  });

  testWidgets('without room, the setlist menu is the narrow list', (
    tester,
  ) async {
    await _pumpSetlists(tester, const Size(500, 900));
    final setlist = Library.shared.visibleSetlists.first;
    await tester.longPress(find.text(setlist.name));
    await tester.pumpAndSettle();
    expect(find.byType(SetlistRunningOrder), findsNothing);
    expect(tester.getRect(find.byType(RowMenu)).width, RowMenu.width);
    expect(find.text('Select multiple'), findsOneWidget);
  });

  testWidgets('a setlist\'s Add to setlist lists the other setlists', (
    tester,
  ) async {
    await _pumpSetlists(tester, const Size(1200, 1000));
    final setlist = Library.shared.visibleSetlists.first;
    await tester.longPress(find.text(setlist.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to setlist'));
    await tester.pumpAndSettle();
    final menu = find.byType(AddToSetlistMenu);
    expect(menu, findsOneWidget);
    expect(
      find.descendant(of: menu, matching: find.text(setlist.name)),
      findsNothing,
    );
  });

  testWidgets('with two libraries, a score menu\'s Libraries opens them in '
      'its place', (tester) async {
    Library.shared
      ..addLibrary('Choir')
      ..switchLibrary('');
    await _pumpScores(tester, const Size(1200, 1400));
    await tester.longPress(find.text(sampleScores[1].title).first);
    await tester.pump();
    await tester.tap(find.text('Libraries'));
    await tester.pump();
    expect(find.byType(ScoreLibraryOptions), findsOneWidget);
    expect(find.text('Select multiple'), findsNothing);
  });

  testWidgets('Add to setlist stays inside the panel with many setlists', (
    tester,
  ) async {
    for (var i = 0; i < 25; i++) {
      Library.shared.saveSetlist(
        Setlist(
          id: 'new',
          name: 'Set $i',
          meta: '',
          scoreIds: [sampleScores[2].id],
        ),
      );
    }
    await _pumpScores(tester, const Size(1200, 1000));
    await tester.longPress(find.text(sampleScores[1].title).first);
    await tester.pump();
    await tester.tap(find.text('Add to setlist'));
    await tester.pump();
    final menu = tester.getRect(find.byType(AddToSetlistMenu));
    expect(menu.top, greaterThanOrEqualTo(0));
    expect(menu.bottom, lessThanOrEqualTo(1000));
    final button = find.byType(NewSetlistWithThisButton);
    await tester.ensureVisible(button);
    await tester.pump();
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(menu.bottom));
  });

  testWidgets('a menu open on a score that is gone for good closes', (
    tester,
  ) async {
    await _pumpScores(tester, const Size(1200, 1000));
    final score = sampleScores[1];
    await tester.longPress(find.text(score.title).first);
    await tester.pump();
    expect(find.byType(RowMenu), findsOneWidget);
    Library.shared
      ..trashScores([score.id])
      ..emptyTrash();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(RowMenu), findsNothing);
  });
}
