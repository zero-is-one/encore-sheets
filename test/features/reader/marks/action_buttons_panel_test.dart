import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/marks/action_buttons_editor.dart';
import 'package:encore_sheets/features/reader/marks/action_buttons_panel.dart';
import 'package:encore_sheets/features/reader/marks/link_navigation.dart';
import 'package:encore_sheets/features/reader/marks/placing_bar.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<ActionButtonsEditor> _open(WidgetTester tester, ScoreMarks m) async {
  final e = ActionButtonsEditor(m);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topRight,
          child: SizedBox(
            // Wide: the test font draws every letter a full square.
            width: 640,
            height: 760,
            child: ActionButtonsPanel(
              editor: e,
              page: 0,
              pageCount: 4,
              run: LinkRun(),
              onStep: (_) {},
              onDone: () {},
              onApplySize: (_, _) {},
            ),
          ),
        ),
      ),
    ),
  );
  return e;
}

void main() {
  testWidgets('a link tile asks for the start, then where it lands', (
    tester,
  ) async {
    final m = ScoreMarks.empty(1);
    final e = await _open(tester, m);
    expect(find.text('Links · 0'), findsOneWidget);
    await tester.tap(find.text('To Coda'));
    await tester.pump();
    expect(e.placing, Placing.linkStart);
    e.tapPage(1, const Offset(0.5, 0.5), buttonLabel: '');
    await tester.pump();
    expect(e.placing, Placing.linkLanding);
    expect(find.text('p. 1 / 4'), findsOneWidget);
    e.tapPage(3, const Offset(0.1, 0.1), buttonLabel: '');
    await tester.pump();
    expect(find.text('Links · 1'), findsOneWidget);
    expect(find.text('LINK 1'), findsOneWidget);
    expect(find.text('Starts on page 2, lands on page 4'), findsOneWidget);
  });

  testWidgets('a button tile places a button and shows its setting', (
    tester,
  ) async {
    final m = ScoreMarks.empty(1);
    final e = await _open(tester, m);
    await tester.tap(find.text('Buttons · 0'));
    await tester.pump();
    await tester.tap(find.text('Set metronome tempo').first);
    await tester.pump();
    expect(e.placing, Placing.button);
    e.tapPage(0, const Offset(0.5, 0.5), buttonLabel: '');
    await tester.pump();
    expect(find.text('Buttons · 1'), findsOneWidget);
    expect(find.text('SETTING'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '96');
    expect(m.buttons.single.value, '96');
    expect(e.canUndo, isTrue);
  });

  testWidgets('while placing, the bar says the step, turns and cancels', (
    tester,
  ) async {
    final e = ActionButtonsEditor(ScoreMarks.empty(1));
    var stepped = 0;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 1200,
              child: ListenableBuilder(
                listenable: e,
                builder: (context, _) => PlacingBar(
                  editor: e,
                  page: 0,
                  pageCount: 4,
                  onStep: (d) => stepped += d,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    e.startLink('Coda');
    await tester.pump();
    expect(find.textContaining('Tap where the link starts'), findsOneWidget);
    e.tapPage(0, const Offset(0.5, 0.5), buttonLabel: '');
    await tester.pump();
    expect(find.textContaining('turn to where it jumps'), findsOneWidget);
    expect(find.text('p. 1 / 4'), findsOneWidget);
    await tester.tap(find.byType(RoundIconButton).last);
    expect(stepped, 1);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(e.placing, Placing.nothing);
  });
}
