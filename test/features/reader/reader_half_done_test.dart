import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers_popover.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_draft.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_maker.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/styled_text.dart';
import 'package:encore_sheets/features/reader/browse/batch_edit_panel.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'reader_turns_helpers.dart';

/// Something half done over the page isn't lost without a question,
/// whatever would take it away.
void main() {
  setUp(() {
    Library.shared = Library.sample();
    MidiHub.shared = MidiHub();
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settleReader(tester);
  }

  int openScore(WidgetTester tester) =>
      tester.widget<ReaderScreen>(find.byType(ReaderScreen).last).score.id;

  /// The score its tab shows: the setlist piece reached.
  int? showing() => ReaderTabs.shared.current?.scoreId;

  /// The leader goes to [s].
  void leaderOn(Score s) {
    final st = (title: s.title, uid: s.uid, page: 0);
    final e = Ensemble.shared;
    e
      ..update(
        () => e
          ..role = EnsembleRole.follow
          ..state = st,
      )
      ..onLeaderMoved!(st);
    addTearDown(
      () => e
        ..role = EnsembleRole.none
        ..state = null,
    );
  }

  group('a stamp being made', () {
    final question = find.text('Discard changes?');

    Future<void> make(WidgetTester tester, {String text = ''}) async {
      final score = sampleScores.first;
      openPdf(score, FakePdf(4));
      addTearDown(() => stampMaker.value = null);
      await pumpReader(tester, [score]);
      await tap(tester, find.byTooltip('Annotate'));
      openStampMaker(text: text);
      await settleReader(tester);
      expect(find.byType(StampStudio), findsOneWidget);
    }

    void draw() => stampMaker.value!.startStroke(const Offset(20, 20));

    testWidgets('a leader waits for it, MIDI opens nothing', (tester) async {
      await make(tester);
      draw();
      final there = sampleScores[1];
      MidiHub.shared.scores[there.id] = ScoreMidi(
        trigger: MidiMessage.fromBytes(const [0xC0, 5]),
      );
      MidiHub.shared.receive((bytes: const [0xC0, 5], device: 'Pedal'));
      await settleReader(tester);
      expect(find.byType(StampStudio), findsOneWidget);
      leaderOn(there);
      await settleReader(tester);
      expect(find.byType(StampStudio), findsOneWidget);
      expect(openScore(tester), sampleScores.first.id);

      await tap(tester, find.text('Cancel'));
      await settleReader(tester);
      expect(openScore(tester), there.id);
      await closeReader(tester);
    });

    testWidgets('a link or file asks once something is drawn', (tester) async {
      await make(tester);
      expect(UnsavedWork.save(), isNull);
      draw();
      var going = UnsavedWork.save();
      await settleReader(tester);
      expect(question, findsOneWidget);
      await tap(tester, find.text('Keep editing'));
      expect(await going, isFalse);
      expect(stampMaker.value!.strokes, hasLength(1));

      going = UnsavedWork.save();
      await settleReader(tester);
      await tap(tester, find.text('Discard'));
      expect(await going, isTrue);
      expect(find.byType(StampStudio), findsNothing);
      await closeReader(tester);
    });

    for (final (what, change) in <(String, void Function(StampDraft))>[
      ('font', (d) => d.font = StampFont.values.last),
      ('frame', (d) => d.frame = TextFrame.values.last),
      ('size', (d) => d.size += 10),
    ]) {
      testWidgets('a link or file asks about the $what of a searched text', (
        tester,
      ) async {
        await make(tester, text: 'dolce');
        expect(UnsavedWork.save(), isNull);
        final draft = stampMaker.value!..set(() => change(stampMaker.value!));
        expect(draft.text, 'dolce');
        final going = UnsavedWork.save();
        await settleReader(tester);
        expect(question, findsOneWidget);
        await tap(tester, find.text('Keep editing'));
        expect(await going, isFalse);
        expect(stampMaker.value, draft);
        await closeReader(tester);
        // Left unfinished: not for the next test.
        openStampMaker();
        closeStampMaker();
      });
    }

    testWidgets('markup ending with it open keeps it for the next time', (
      tester,
    ) async {
      await make(tester);
      draw();
      await closeReader(tester);
      expect(stampMaker.value, isNull);
      openStampMaker();
      expect(stampMaker.value!.strokes, hasLength(1));
      closeStampMaker();
      openStampMaker();
      expect(stampMaker.value!.strokes, isEmpty);
    });
  });

  group('a layer name being typed is kept when', () {
    void midi(Score s) {
      MidiHub.shared.scores[s.id] = ScoreMidi(
        trigger: MidiMessage.fromBytes(const [0xC0, 5]),
      );
      MidiHub.shared.receive((bytes: const [0xC0, 5], device: 'Pedal'));
    }

    for (final (what, setlist, goes) in [
      ('a leader opens another score', false, leaderOn),
      ('a leader goes on in the setlist', true, leaderOn),
      ('MIDI opens another score', false, midi),
      ('MIDI goes on in the setlist', true, midi),
    ]) {
      testWidgets(what, (tester) async {
        ScoreInk.clearCache();
        final [here, there] = sampleScores.take(2).toList();
        openPdf(here, FakePdf(2));
        openPdf(there, FakePdf(2));
        await pumpReader(tester, setlist ? [here, there] : [here]);
        await tap(tester, find.byTooltip('Annotate'));
        await tap(tester, find.byTooltip('More'));
        await tap(tester, find.text('Layers'));
        await tap(tester, find.byTooltip('Add a layer to this score'));
        await tester.enterText(
          find.descendant(
            of: find.byType(LayersPopover),
            matching: find.byType(TextField),
          ),
          'Anna',
        );
        goes(there);
        await settleReader(tester);
        // A setlist goes on in the same reader.
        expect(openScore(tester), setlist ? here.id : there.id);
        expect(showing(), there.id);
        expect(ScoreInk.of(here.id).ownLayers.single.name, 'Anna');
        await closeReader(tester);
      });
    }

    testWidgets('a leader goes on in the setlist under a dialog, which keeps '
        'what is typed in it', (tester) async {
      ScoreInk.clearCache();
      final [here, there] = sampleScores.take(2).toList();
      openPdf(here, FakePdf(2));
      openPdf(there, FakePdf(2));
      await pumpReader(tester, [here, there]);
      await tap(tester, find.byTooltip('Annotate'));
      await tap(tester, find.byTooltip('More'));
      await tap(tester, find.text('Layers'));
      await tap(tester, find.byTooltip('Add a layer to this score'));
      await tester.enterText(
        find.descendant(
          of: find.byType(LayersPopover),
          matching: find.byType(TextField),
        ),
        'Anna',
      );
      final field = FocusNode();
      addTearDown(field.dispose);
      showDialog<void>(
        context: tester.element(find.byType(ReaderScreen)),
        builder: (_) => Dialog(
          child: TextField(
            key: const ValueKey('passcode'),
            focusNode: field,
            autofocus: true,
          ),
        ),
      ).ignore();
      await settleReader(tester);
      var editorSaved = false;
      Future<bool>? editor() {
        editorSaved = true;
        return null;
      }

      UnsavedWork.screens.add(editor);
      addTearDown(() => UnsavedWork.screens.remove(editor));
      await tester.enterText(find.byKey(const ValueKey('passcode')), '12');
      leaderOn(there);
      await settleReader(tester);
      expect(showing(), there.id);
      expect(ScoreInk.of(here.id).ownLayers.single.name, 'Anna');
      expect(find.text('12'), findsOneWidget);
      expect(field.hasPrimaryFocus, isTrue);
      expect(editorSaved, isFalse);
      await closeReader(tester);
    });
  });

  group('edits to several scores', () {
    final panel = find.byType(BatchEditPanel);

    Future<void> open(WidgetTester tester) async {
      final score = sampleScores.first;
      openPdf(score, FakePdf(4));
      await pumpReader(tester, [score]);
      await tap(
        tester,
        find.descendant(
          of: find.byType(ReaderTopBar),
          matching: find.byTooltip('Scores'),
        ),
      );
      await tap(tester, find.byTooltip('Select'));
      await tap(tester, find.text('Select all'));
      await tap(tester, find.text('Edit details'));
    }

    Future<void> edit(WidgetTester tester) async {
      await open(tester);
      final grade = find.descendant(of: panel, matching: find.text('Grade 3'));
      await tester.ensureVisible(grade);
      await settleReader(tester);
      await tap(tester, grade);
    }

    /// Types a tag, without Enter.
    Future<void> type(WidgetTester tester) async {
      await open(tester);
      final add = find.descendant(of: panel, matching: find.text('Add'));
      await tester.ensureVisible(add.last);
      await settleReader(tester);
      await tap(tester, add.last);
      await tester.enterText(
        find.descendant(of: panel, matching: find.byType(TextField)),
        'Recital',
      );
      await settleReader(tester);
    }

    final question = find.text('Discard changes?');

    testWidgets('Escape and a tap on the page ask, and Discard closes', (
      tester,
    ) async {
      await edit(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settleReader(tester);
      expect(question, findsOneWidget);
      await tap(tester, find.text('Keep editing'));
      expect(panel, findsOneWidget);

      await tester.tapAt(const Offset(1150, 700));
      await settleReader(tester);
      expect(question, findsOneWidget);
      await tap(tester, find.text('Discard'));
      expect(panel, findsNothing);
      expect(UnsavedWork.mayGo(), isNull);
      await closeReader(tester);
    });

    for (final (what, goes) in [
      ('a link or file', UnsavedWork.save),
      ('another way out', UnsavedWork.mayGo),
    ]) {
      testWidgets('$what asks about a first tag still being typed', (
        tester,
      ) async {
        await type(tester);
        final going = goes();
        expect(going, isNotNull);
        await settleReader(tester);
        expect(question, findsOneWidget);
        await tap(tester, find.text('Keep editing'));
        expect(await going, isFalse);
        expect(
          find.descendant(of: panel, matching: find.textContaining('Recital')),
          findsOneWidget,
        );
        await closeReader(tester);
      }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
    }

    testWidgets('a pedal turns the page behind them', (tester) async {
      await edit(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await settleReader(tester);
      expect(readerView(tester).page, isPositive);
      expect(question, findsNothing);
      expect(panel, findsOneWidget);
      await closeReader(tester);
    });

    testWidgets('a leader waits for a first tag still being typed', (
      tester,
    ) async {
      await type(tester);
      leaderOn(sampleScores[1]);
      await settleReader(tester);
      expect(openScore(tester), sampleScores.first.id);
      expect(
        find.descendant(of: panel, matching: find.textContaining('Recital')),
        findsOneWidget,
      );
      await closeReader(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets("a pedal's button opens no score over a first tag still being "
        'typed', (tester) async {
      final [here, there] = sampleScores.take(2).toList();
      ScoreMarks.of(here.id).buttons
        ..clear()
        ..add(
          PageButton(
            page: 0,
            at: const Offset(0.5, 0.5),
            label: 'On',
            action: ButtonAction.openScore,
            value: Library.shared.byId(there.id).uid,
          ),
        );
      addTearDown(() => ScoreMarks.forget(here.id));
      const press = [0xB0, 22, 127];
      MidiHub.shared.bind(
        ReaderAction.nextButton,
        MidiMessage.fromBytes(press),
      );
      await type(tester);
      MidiHub.shared.receive((bytes: press, device: 'Pedal'));
      await settleReader(tester);
      expect(openScore(tester), here.id);
      expect(
        find.descendant(of: panel, matching: find.textContaining('Recital')),
        findsOneWidget,
      );

      // With them done, it opens.
      final cancel = find.descendant(of: panel, matching: find.text('Cancel'));
      await tester.ensureVisible(cancel);
      await settleReader(tester);
      await tap(tester, cancel);
      MidiHub.shared.receive((bytes: press, device: 'Pedal'));
      await settleReader(tester);
      expect(openScore(tester), there.id);
      await closeReader(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    for (final (what, action, value) in [
      ('an Open score button for this score', ButtonAction.openScore, 'this:3'),
      ('a Page button', ButtonAction.page, '3'),
      ('a Last page button', ButtonAction.pieceEnd, ''),
    ]) {
      testWidgets('$what turns the page behind a first tag still being typed', (
        tester,
      ) async {
        final here = sampleScores.first;
        ScoreMarks.of(here.id).buttons
          ..clear()
          ..add(
            PageButton(
              page: 0,
              at: const Offset(0.5, 0.5),
              label: 'On',
              action: action,
              value: value.replaceFirst(
                'this',
                Library.shared.byId(here.id).uid,
              ),
            ),
          );
        addTearDown(() => ScoreMarks.forget(here.id));
        const press = [0xB0, 22, 127];
        MidiHub.shared.bind(
          ReaderAction.nextButton,
          MidiMessage.fromBytes(press),
        );
        await type(tester);
        MidiHub.shared.receive((bytes: press, device: 'Pedal'));
        await settleReader(tester);
        expect(readerView(tester).page, isPositive);
        expect(question, findsNothing);
        expect(
          find.descendant(of: panel, matching: find.textContaining('Recital')),
          findsOneWidget,
        );
        await closeReader(tester);
      }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
    }

    testWidgets('a pedal turns the page behind a first tag still being typed', (
      tester,
    ) async {
      const press = [0xB0, 23, 127];
      MidiHub.shared.bind(ReaderAction.next, MidiMessage.fromBytes(press));
      await type(tester);
      MidiHub.shared.receive((bytes: press, device: 'Pedal'));
      await settleReader(tester);
      expect(readerView(tester).page, isPositive);
      expect(question, findsNothing);
      expect(
        find.descendant(of: panel, matching: find.textContaining('Recital')),
        findsOneWidget,
      );
      await closeReader(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('a leader waits for them, a link or file asks', (tester) async {
      await edit(tester);
      final there = sampleScores[1];
      leaderOn(there);
      await settleReader(tester);
      expect(panel, findsOneWidget);

      final going = UnsavedWork.save();
      expect(going, isNotNull);
      await settleReader(tester);
      expect(question, findsOneWidget);
      await tap(tester, find.text('Keep editing'));
      expect(await going, isFalse);
      expect(panel, findsOneWidget);

      final cancel = find.descendant(of: panel, matching: find.text('Cancel'));
      await tester.ensureVisible(cancel);
      await settleReader(tester);
      await tap(tester, cancel);
      await settleReader(tester);
      expect(openScore(tester), there.id);
      await closeReader(tester);
    });
  });
}
