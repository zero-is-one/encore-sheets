import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/kept_popover.dart';
import 'package:encore_sheets/features/reader/widgets/score_dropdown.dart';
import 'package:encore_sheets/features/reader/widgets/score_menus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  Future<void> show(WidgetTester tester, int opens, {bool shown = true}) async {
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
                      onDismiss: () {},
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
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
    expect(find.text(sampleScores.first.title), findsOneWidget);
  });

  testWidgets('many setlists stay on the screen and scroll', (tester) async {
    addSetlists(25);
    await show(tester, 1);
    expect(tester.getRect(find.byType(ScoreDropdown)).bottom, lessThan(600));
    final add = find.textContaining('Add to setlist');
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(AddToSetlistMenu)).bottom, lessThan(600));
    final last = find.byType(NewSetlistWithThisButton);
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    expect(tester.getRect(last).bottom, lessThan(600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a setlist made from several scores is named in the app’s '
      'language', (tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        locale: const Locale('de'),
        home: Scaffold(
          body: AddToSetlistMenu(
            scoreIds: [sampleScores[0].id, sampleScores[1].id],
            onDone: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = {for (final l in Library.shared.setlists) l.id};
    final button = find.byType(NewSetlistWithThisButton);
    await tester.ensureVisible(button);
    await tester.tap(button);
    final made = Library.shared.setlists.firstWhere(
      (l) => !before.contains(l.id),
    );
    expect(made.name, isNot('New setlist'));
  });
}
