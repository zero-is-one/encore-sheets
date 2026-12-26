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
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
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
}
