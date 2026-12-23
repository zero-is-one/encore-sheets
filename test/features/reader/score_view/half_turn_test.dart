import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/score_layout.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/score_view/turn_motion.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../reader_turns_helpers.dart';

void main() {
  final here = FakePdf(4);
  final next = FakePdf(2);

  Future<void> show(
    WidgetTester tester,
    FakePdf document,
    int page, {
    bool half = false,
    int direction = 1,
  }) => tester.pumpWidget(
    LocalizedApp(
      home: ScoreView(
        document: document,
        pieceRevision: identical(document, here) ? 0 : 1,
        page: page,
        direction: direction,
        twoUp: false,
        scrollMode: false,
        layout: ScoreLayout(halfView: true, half: half),
        paper: Paper.white,
        prefs: ReaderPrefs(),
        enabled: true,
        nextPiece: identical(document, here)
            ? ScoreNeighbour(
                document: next,
                first: 0,
                twoUp: false,
                continuous: false,
                layout: const ScoreLayout(halfView: true),
                paper: Paper.white,
              )
            : null,
        onTurn: (_) {},
        onPastEnd: (_) {},
        onPageChanged: (_) {},
        onToggleControls: () {},
        onAnnotate: () {},
      ),
    ),
  );

  /// How far the page showing has turned in (1: still).
  double turned(WidgetTester tester) =>
      tester.widget<TurnMotion>(find.byType(TurnMotion)).animation.value;

  for (final kind in [
    PageTransition.slide,
    PageTransition.fade,
    PageTransition.curl,
  ]) {
    testWidgets(
      'half-page turns keep still what already shows (${kind.name})',
      (tester) async {
        final was = GeneralSettings.shared.transition;
        GeneralSettings.shared.transition = kind;
        addTearDown(() => GeneralSettings.shared.transition = was);
        await show(tester, here, 0);
        await tester.pumpAndSettle();

        // Both halves on, then back again.
        await show(tester, here, 0, half: true);
        expect(turned(tester), 1);
        await show(tester, here, 1);
        expect(turned(tester), 1);
        await show(tester, here, 0, half: true, direction: -1);
        expect(turned(tester), 1);

        // A whole page (no stop at its split) still turns in.
        await show(tester, here, 0, direction: -1);
        await show(tester, here, 1);
        expect(turned(tester), lessThan(1));
        await tester.pumpAndSettle();

        // On into the setlist's next piece, and back.
        await show(tester, here, 3);
        await tester.pumpAndSettle();
        await show(tester, here, 3, half: true);
        await show(tester, next, 0);
        expect(turned(tester), 1);
        await show(tester, here, 3, half: true, direction: -1);
        expect(turned(tester), 1);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
