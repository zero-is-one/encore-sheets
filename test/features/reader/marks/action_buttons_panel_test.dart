import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/marks/action_buttons_editor.dart';
import 'package:encore_sheets/features/reader/marks/action_buttons_panel.dart';
import 'package:encore_sheets/features/reader/marks/link_navigation.dart';
import 'package:encore_sheets/features/reader/marks/page_strip.dart';
import 'package:encore_sheets/features/reader/marks/placing_bar.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<ActionButtonsEditor> _open(
  WidgetTester tester,
  ScoreMarks m, {
  int page = 0,
  ValueChanged<int>? onGoTo,
}) async {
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
              page: page,
              run: LinkRun(),
              onGoTo: onGoTo ?? (_) {},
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

Widget _bar(ActionButtonsEditor e, {ValueChanged<int>? onStep}) => LocalizedApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: 1400,
        child: ListenableBuilder(
          listenable: e,
          builder: (context, _) => PlacingBar(
            editor: e,
            page: 0,
            pageCount: 4,
            onStep: onStep ?? (_) {},
            thumb: (_, _) => const SizedBox.expand(),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  test('every button action is in exactly one group', () {
    final grouped = [for (final g in ActionGroup.values) ...g.actions];
    expect(grouped.toSet(), ButtonAction.values.toSet());
    expect(grouped.length, ButtonAction.values.length);
  });

  testWidgets('one list grouped by page; a line opens its settings', (
    tester,
  ) async {
    final m = ScoreMarks.empty(1);
    final l = JumpLink(
      label: 'D.S. al Coda',
      from: 3,
      at: const Offset(0.8, 0.7),
      to: 0,
      landing: const Offset(0.3, 0.2),
      color: nextLinkColor(0),
    );
    m.links.add(l);
    m.buttons.add(
      PageButton(
        page: 3,
        at: const Offset(0.3, 0.4),
        label: '',
        action: ButtonAction.tempo,
      ),
    );
    int? went;
    final e = await _open(tester, m, page: 3, onGoTo: (p) => went = p);
    expect(find.text('PAGE 1'), findsOneWidget);
    expect(find.text('PAGE 4 · SHOWING'), findsOneWidget);
    expect(find.text('D.S. al Coda lands here'), findsOneWidget);
    expect(find.text('to p.1'), findsOneWidget);
    expect(find.text('Set metronome tempo'), findsOneWidget);
    await tester.tap(find.text('D.S. al Coda lands here'));
    await tester.pump();
    expect(went, 0);
    expect(e.selectedLink, l);
    expect(find.text('LINK 1'), findsOneWidget);
    await tester.tap(find.byType(RoundIconButton).first);
    await tester.pump();
    expect(e.selectedLink, isNull);
    expect(find.text('Add a link or button'), findsOneWidget);
  });

  testWidgets('Add names each link kind and groups the actions', (
    tester,
  ) async {
    final m = ScoreMarks.empty(1);
    final e = await _open(tester, m);
    expect(find.textContaining('Nothing here yet'), findsOneWidget);
    await tester.tap(find.text('Add a link or button'));
    await tester.pump();
    expect(find.text('Back to the sign you tap'), findsOneWidget);
    expect(find.text('Set metronome tempo'), findsNothing);
    await tester.tap(find.text('Metronome and pitch'));
    await tester.pump();
    await tester.tap(find.text('Set metronome tempo'));
    await tester.pump();
    expect(e.placing, Placing.button);
    e.tapPage(0, const Offset(0.5, 0.5), buttonLabel: '');
    await tester.pump();
    expect(e.view, PanelView.list);
    expect(find.text('SETTING'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '96');
    expect(m.buttons.single.value, '96');
    expect(e.canUndo, isTrue);
  });

  test('a link asks for the start, then where it lands', () {
    final m = ScoreMarks.empty(1);
    final e = ActionButtonsEditor(m)..startLink('To Coda');
    expect(e.placing, Placing.linkStart);
    e.tapPage(1, const Offset(0.5, 0.5), buttonLabel: '');
    expect(e.placing, Placing.linkLanding);
    expect(e.landingPage, 1);
    final l = e.tapPage(3, const Offset(0.1, 0.1), buttonLabel: '');
    expect(l, isNotNull);
    expect((l!.from, l.to), (1, 3));
    expect(e.selectedLink, l);
  });

  test('D.C. lands at the top of page 1 with no second tap', () {
    final m = ScoreMarks.empty(1);
    final e = ActionButtonsEditor(m)..startLink('D.C.', landsAtStart: true);
    final l = e.tapPage(4, const Offset(0.9, 0.8), buttonLabel: '');
    expect(l, isNotNull);
    expect((l!.from, l.to, l.landing), (4, 0, scoreStartLanding));
    expect(e.placing, Placing.nothing);
    final dropped = e.dropLinkTile(
      'D.C.',
      2,
      const Offset(0.5, 0.5),
      landsAtStart: true,
    );
    expect(dropped?.to, 0);
    expect(m.links, hasLength(2));
  });

  testWidgets('the bar names both steps; the strip picks the landing', (
    tester,
  ) async {
    final e = ActionButtonsEditor(ScoreMarks.empty(1));
    var stepped = 0;
    await tester.pumpWidget(_bar(e, onStep: (d) => stepped += d));
    e.startLink('Coda');
    await tester.pump();
    expect(find.text('Tap where it starts'), findsOneWidget);
    expect(find.text('Tap where it lands'), findsOneWidget);
    expect(find.byType(PageStrip), findsNothing);
    await tester.tap(find.byType(RoundIconButton).last);
    expect(stepped, 1);
    e.tapPage(0, const Offset(0.5, 0.5), buttonLabel: '');
    await tester.pump();
    expect(find.byType(PageStrip), findsOneWidget);
    await tester.tap(find.text('3'));
    await tester.pump();
    expect(e.landingPage, 2);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(e.placing, Placing.nothing);
  });

  testWidgets('a D.C. bar shows its landing as already known', (tester) async {
    final e = ActionButtonsEditor(ScoreMarks.empty(1));
    await tester.pumpWidget(_bar(e));
    e.startLink('D.C.', landsAtStart: true);
    await tester.pump();
    expect(find.text('Lands at the top of page 1'), findsOneWidget);
    expect(find.text('Tap where it lands'), findsNothing);
  });
}
