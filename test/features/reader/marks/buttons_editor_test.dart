import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/marks/action_buttons_editor.dart';
import 'package:encore_sheets/features/reader/marks/buttons_editor_layer.dart';
import 'package:encore_sheets/features/reader/marks/link_navigation.dart';
import 'package:encore_sheets/features/reader/marks/page_strip.dart';
import 'package:encore_sheets/features/reader/marks/placing_bar.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/metronome.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// The editor's bar, and its menu or card, over a wide screen.
Future<ActionButtonsEditor> _open(
  WidgetTester tester,
  ScoreMarks m, {
  int page = 0,
  ValueChanged<int>? onGoTo,
  Metronome? metronome,
}) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final e = ActionButtonsEditor(m, metronome: metronome);
  late AppLocalizations l10n;
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Builder(
          builder: (context) {
            l10n = context.l10n;
            return ListenableBuilder(
              listenable: e,
              builder: (context, _) => ButtonsEditorLayer(
                editor: e,
                page: page,
                run: LinkRun(),
                onGoTo: onGoTo ?? (_) {},
                onDone: () {},
                onPick: (c) => e.placeAtSpot(c, l10n),
                onChange: (c) => e.changeTo(c, l10n),
                onApplySize: (_, _) {},
              ),
            );
          },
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

Future<AppLocalizations> _l10n() =>
    AppLocalizations.delegate.load(const Locale('en'));

void main() {
  test('every button action is in exactly one group', () {
    final grouped = [for (final g in ActionGroup.values) ...g.actions];
    expect(grouped.toSet(), ButtonAction.values.toSet());
    expect(grouped.length, ButtonAction.values.length);
  });

  test('Go to page is left to the Go to jump', () {
    expect(pickableActions, isNot(contains(ButtonAction.page)));
    expect(pickableActions, hasLength(ButtonAction.values.length - 1));
  });

  testWidgets('All lists everything by page; a line opens its card', (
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
    expect(find.text('All 2'), findsOneWidget);
    expect(find.text('PAGE 1'), findsNothing);
    await tester.tap(find.text('All 2'));
    await tester.pump();
    expect(find.text('PAGE 1'), findsOneWidget);
    expect(find.text('PAGE 4 · SHOWING'), findsOneWidget);
    expect(find.text('D.S. al Coda lands here'), findsOneWidget);
    expect(find.text('Set metronome tempo'), findsOneWidget);
    await tester.tap(find.text('D.S. al Coda lands here'));
    await tester.pump();
    expect(went, 0);
    expect(e.selectedLink, l);
    expect(e.drawer, EditorDrawer.none);
    expect(find.text('WHEN TAPPED'), findsOneWidget);
    expect(find.text('Starts on page 4, lands on page 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    expect(e.selectedLink, isNull);
    expect(find.text('WHEN TAPPED'), findsNothing);
  });

  testWidgets('a tap on an empty spot asks what a tap there does', (
    tester,
  ) async {
    final m = ScoreMarks.empty(1);
    final e = await _open(tester, m);
    e
      ..pointer = const Offset(300, 400)
      ..tapSpot(2, const Offset(0.4, 0.6));
    await tester.pump();
    expect(find.text('What happens when you tap here?'), findsOneWidget);
    expect(find.text('GO SOMEWHERE'), findsOneWidget);
    expect(find.text('DO SOMETHING'), findsOneWidget);
    expect(find.text('Go to page'), findsNothing);
    await tester.tap(find.text('Set metronome tempo'));
    await tester.pump();
    final b = m.buttons.single;
    expect(
      (b.page, b.at, b.action),
      (2, const Offset(0.4, 0.6), ButtonAction.tempo),
    );
    expect(e.spot, isNull);
    expect(e.selectedButton, b);
    expect(find.text('SETTING'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '96');
    expect(b.value, '96');
    expect(e.canUndo, isTrue);
  });

  testWidgets('Wait first is set on the card, in seconds or bars', (
    tester,
  ) async {
    final b = PageButton(
      page: 0,
      at: Offset.zero,
      label: '',
      action: ButtonAction.audio,
    );
    final open = PageButton(
      page: 0,
      at: Offset.zero,
      label: '',
      action: ButtonAction.audioPlayer,
    );
    final m = ScoreMarks.empty(1)..buttons.addAll([b, open]);
    final e = await _open(tester, m);
    e.selectButton(b);
    await tester.pump();
    expect(find.text('WAIT FIRST'), findsOneWidget);
    expect(find.text('None'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Longer wait'));
    await tester.tap(find.byTooltip('Shorter wait'));
    expect(b.wait, 0);
    await tester.tap(find.byTooltip('Longer wait'));
    await tester.pump();
    await tester.tap(find.byTooltip('Longer wait'));
    await tester.pump();
    expect(find.text('2 s'), findsOneWidget);
    await tester.tap(find.text('Bars'));
    await tester.pump();
    expect(find.text('2 bars'), findsOneWidget);
    expect((b.wait, b.waitUnit), (2, WaitUnit.bars));
    e.selectButton(open);
    await tester.pump();
    expect(find.text('WAIT FIRST'), findsNothing);
  });

  testWidgets('a Note is placed, then written over several lines', (
    tester,
  ) async {
    final m = ScoreMarks.empty(1);
    final e = await _open(tester, m);
    e
      ..pointer = const Offset(300, 400)
      ..tapSpot(0, const Offset(0.4, 0.6));
    await tester.pump();
    await tester.ensureVisible(find.text('Note'));
    await tester.tap(find.text('Note'));
    await tester.pump();
    final b = m.buttons.single;
    expect(b.action, ButtonAction.note);
    const text = 'Breathe before the F♯.\nWatch the cello.';
    await tester.enterText(find.byType(TextField).last, text);
    expect(b.value, text);
    // Typing is one step to undo.
    await tester.enterText(find.byType(TextField).last, 'Less');
    e.undo();
    expect(m.buttons.single.value, '');
  });

  testWidgets("Open score's page can be emptied to type another", (
    tester,
  ) async {
    Library.shared = Library.sample();
    final uid = Library.shared.visibleScores.first.uid;
    final b = PageButton(
      page: 0,
      at: Offset.zero,
      label: '',
      action: ButtonAction.openScore,
      value: '$uid:3',
    );
    final e = await _open(tester, ScoreMarks.empty(1)..buttons.add(b));
    e.selectButton(b);
    await tester.pumpAndSettle();
    final field = find.byType(TextField).last;
    String text() => tester.widget<TextField>(field).controller!.text;
    expect(text(), '3');
    for (final typed in ['', '0', '']) {
      await tester.enterText(field, typed);
      await tester.pumpAndSettle();
      expect(text(), typed);
      expect(b.value, '$uid:3');
    }
    await tester.enterText(field, '5');
    await tester.pumpAndSettle();
    expect(text(), '5');
    expect(b.value, '$uid:5');
    // Left empty: the page it still opens shows again.
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(text(), '5');
    expect(b.value, '$uid:5');
  });

  testWidgets('from the pencil, the note takes the keyboard', (tester) async {
    final b = PageButton(
      page: 0,
      at: Offset.zero,
      label: '',
      action: ButtonAction.note,
      value: 'Softer',
    );
    final m = ScoreMarks.empty(1)..buttons.add(b);
    final e = await _open(tester, m);
    bool focused() => tester
        .state<EditableTextState>(find.byType(EditableText).last)
        .widget
        .focusNode
        .hasFocus;
    e.selectButton(b);
    await tester.pump();
    expect(focused(), isFalse);
    e.close();
    await tester.pump();
    e.selectButton(b, write: true);
    await tester.pump();
    await tester.pump();
    expect(focused(), isTrue);
  });

  test('a jump picked for a spot asks where it lands', () async {
    final l10n = await _l10n();
    final m = ScoreMarks.empty(1);
    final e = ActionButtonsEditor(m)..tapSpot(1, const Offset(0.5, 0.5));
    expect(e.placeAtSpot(const JumpChoice(LinkTile.coda), l10n), isNull);
    expect(e.placing, Placing.linkLanding);
    expect(e.landingPage, 1);
    final l = e.tapPage(3, const Offset(0.1, 0.1));
    expect(l, isNotNull);
    expect((l!.from, l.to, l.label), (1, 3, 'To Coda'));
    expect(e.selectedLink, l);
  });

  test('D.C. lands at the top of page 1 with no second tap', () async {
    final l10n = await _l10n();
    final m = ScoreMarks.empty(1);
    final e = ActionButtonsEditor(m)..tapSpot(4, const Offset(0.9, 0.8));
    final l = e.placeAtSpot(const JumpChoice(LinkTile.dc), l10n);
    expect(l, isNotNull);
    expect((l!.from, l.to, l.landing), (4, 0, scoreStartLanding));
    expect(e.placing, Placing.nothing);
  });

  group('Change', () {
    test('a button becomes a jump, asking where it lands', () async {
      final l10n = await _l10n();
      final m = ScoreMarks.empty(1);
      final e = ActionButtonsEditor(m);
      final b = e.placeButton(
        ButtonAction.tempo,
        2,
        const Offset(0.3, 0.3),
        label: '',
      );
      expect(e.changeTo(const JumpChoice(LinkTile.repeat), l10n), isNull);
      expect(e.placing, Placing.linkLanding);
      // Kept (unseen) until then: closing the editor here loses nothing.
      expect(m.buttons, [b]);
      expect(e.converting, b);
      final l = e.tapPage(0, const Offset(0.2, 0.5))!;
      expect((l.from, l.at, l.to, l.label), (2, b.at, 0, 'Repeat'));
      expect(m.buttons, isEmpty);
      // One step back: the button as it was.
      e.undo();
      expect(m.links, isEmpty);
      expect(m.buttons.single.action, ButtonAction.tempo);
    });

    test('cancelling the landing keeps the button', () async {
      final l10n = await _l10n();
      final m = ScoreMarks.empty(1);
      final e = ActionButtonsEditor(m)
        ..placeButton(ButtonAction.metronome, 0, Offset.zero, label: 'Click');
      e.changeTo(const JumpChoice(LinkTile.coda), l10n);
      e.cancelByUser();
      expect(e.placing, Placing.nothing);
      expect(m.buttons.single.label, 'Click');
      expect(m.links, isEmpty);
    });

    test('a jump becomes a button where it started', () async {
      final l10n = await _l10n();
      final l = JumpLink(
        label: 'Repeat',
        from: 1,
        at: const Offset(0.6, 0.4),
        to: 0,
      );
      final m = ScoreMarks.empty(1)..links.add(l);
      final e = ActionButtonsEditor(m)..selectLink(l);
      e.changeTo(const ActionChoice(ButtonAction.audio), l10n);
      expect(m.links, isEmpty);
      final b = m.buttons.single;
      expect((b.page, b.at, b.action), (1, l.at, ButtonAction.audio));
      expect(e.selectedButton, b);
    });

    test(
      'a jump of another kind takes its name; D.C. lands at the start',
      () async {
        final l10n = await _l10n();
        final l = JumpLink(label: 'Repeat', from: 2, at: Offset.zero, to: 1);
        final custom = JumpLink(
          label: 'Bridge',
          from: 2,
          at: Offset.zero,
          to: 1,
        );
        final m = ScoreMarks.empty(1)..links.addAll([l, custom]);
        final e = ActionButtonsEditor(m)..selectLink(l);
        e.changeTo(const JumpChoice(LinkTile.dc), l10n);
        expect((l.label, l.to, l.landing), ('D.C.', 0, scoreStartLanding));
        e
          ..selectLink(custom)
          ..changeTo(const JumpChoice(LinkTile.coda), l10n);
        expect(custom.label, 'Bridge');
      },
    );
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
    e.tapPage(0, const Offset(0.5, 0.5));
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

  testWidgets('a tempo button counts in the metronome’s beat, or another', (
    tester,
  ) async {
    final metronome = Metronome()
      ..setMeter(6)
      ..setTempo(120, dotted: true);
    addTearDown(metronome.dispose);
    final e = await _open(tester, ScoreMarks.empty(1), metronome: metronome);
    final b = e.placeButton(
      ButtonAction.tempo,
      0,
      const Offset(0.5, 0.5),
      label: '',
    );
    await tester.pump();
    expect(b.dottedBeat, isTrue);
    await tester.enterText(find.byType(TextField).at(1), '70');
    await tester.tap(find.byTooltip('Eighth'));
    await tester.pump();
    expect((b.value, b.dottedBeat), ('210', false));
    expect(find.text('210'), findsOneWidget);
    await tester.tap(find.byTooltip('Dotted quarter'));
    await tester.pump();
    expect((b.value, b.dottedBeat), ('70', true));
    // The metronome keeps its own.
    expect(metronome.bpm, 120);
  });
}
