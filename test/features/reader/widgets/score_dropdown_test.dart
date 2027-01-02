import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/kept_popover.dart';
import 'package:encore_sheets/features/reader/browse/add_to_setlist_menu.dart';
import 'package:encore_sheets/features/reader/browse/menu_page_preview.dart';
import 'package:encore_sheets/features/reader/browse/row_menu.dart';
import 'package:encore_sheets/features/reader/search/recent_searches.dart';
import 'package:encore_sheets/features/reader/widgets/score_dropdown.dart';
import 'package:encore_sheets/features/reader/widgets/score_setlists.dart';
import 'package:encore_sheets/features/reader/widgets/title_menu_parts.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  Future<void> show(
    WidgetTester tester,
    int opens, {
    bool shown = true,
    Size size = const Size(800, 600),
    VoidCallback? onDismiss,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 60,
                child: Center(
                  child: KeptPopover(
                    shown: shown,
                    opens: opens,
                    child: ScoreDropdown(
                      score: sampleScores.first,
                      top: 60,
                      onEdit: () {},
                      onDismiss: onDismiss ?? () {},
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // The page preview may still be loading: no settling.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// [count] setlists, with the open score in each.
  void addSetlists(int count) {
    for (var i = 0; i < count; i++) {
      Library.shared.saveSetlist(
        Setlist(
          id: 'new',
          name: 'Set $i',
          meta: '',
          scoreIds: [sampleScores.first.id],
        ),
      );
    }
  }

  testWidgets('opened again, it shows the score, not Add to setlist', (
    tester,
  ) async {
    await show(tester, 1);
    await tester.tap(find.textContaining('Add to setlist'));
    await tester.pumpAndSettle();
    expect(find.byType(AddToSetlistMenu), findsOneWidget);
    await show(tester, 1, shown: false);
    await show(tester, 2);
    expect(find.byType(AddToSetlistMenu), findsNothing);
    expect(find.textContaining(sampleScores.first.title), findsOneWidget);
  });

  testWidgets('many setlists stay on the screen and scroll', (tester) async {
    addSetlists(25);
    await show(tester, 1, size: const Size(400, 600));
    expect(tester.getRect(find.byType(ScoreDropdown)).bottom, lessThan(600));
    final add = find.textContaining('Add to setlist');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(AddToSetlistMenu)).bottom, lessThan(600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('it is the row menu, without Open or Select multiple', (
    tester,
  ) async {
    await show(tester, 1);
    expect(
      tester.getSize(find.byType(ScoreDropdown)).width,
      ScoreDropdown.minWidth,
    );
    // Read on its own, there is no setlist to switch to.
    expect(find.byType(TitleMenuTabs), findsNothing);
    expect(find.text('Remove from setlist'), findsNothing);
    expect(find.byType(MenuPagePreview), findsOneWidget);
    expect(find.text('Edit details'), findsOneWidget);
    expect(find.text('Duplicate'), findsOneWidget);
    expect(find.text('Open'), findsNothing);
    expect(find.text('Select multiple'), findsNothing);
  });

  for (final size in const [Size(800, 600), Size(400, 800)]) {
    testWidgets('in many setlists, the rest open in the same room '
        '(${size.width.round()} wide)', (tester) async {
      addSetlists(25);
      final recent = Library.shared.setlists.firstWhere(
        (l) => l.name == 'Set 17',
      );
      RecentSearches.shared.openedSetlist(recent.id);
      addTearDown(RecentSearches.shared.clear);
      await show(tester, 1, size: size);
      final all = setlistsWith(sampleScores.first).length;
      final more = find.text('${all - 3} more');
      expect(find.text('Set 17'), findsOneWidget);
      expect(find.text('Set 24'), findsNothing);
      final before = tester.getRect(find.byType(RowMenu));
      await tester.ensureVisible(more);
      await tester.pump();
      await tester.tap(more);
      await tester.pump();
      expect(tester.getRect(find.byType(RowMenu)), before);
      expect(find.text('Edit details').hitTestable(), findsNothing);
      await tester.ensureVisible(find.text('Set 24'));
      await tester.pump();
      expect(find.text('Set 24').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      expect(find.text('Edit details').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Delete shuts it and moves the score to the Trash', (
    tester,
  ) async {
    var shut = 0;
    await show(tester, 1, onDismiss: () => shut++);
    await tester.tap(find.text('Delete'));
    await tester.pump();
    expect(shut, 1);
    expect(Library.shared.isTrashed(sampleScores.first.id), isTrue);
    await tester.pump(const Duration(seconds: 8));
  });

  testWidgets('a setlist made from several scores is named in the app’s '
      'language', (tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        locale: const Locale('de'),
        home: Scaffold(
          body: AddToSetlistMenu(
            scoreIds: [sampleScores[0].id, sampleScores[1].id],
            size: const Size(500, 500),
            onDone: () {},
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = {for (final l in Library.shared.setlists) l.id};
    await tester.tap(find.byIcon(TablerIcons.plus).last);
    final made = Library.shared.setlists.firstWhere(
      (l) => !before.contains(l.id),
    );
    expect(made.name, isNot('New setlist'));
  });
}
