import 'dart:io';

import 'package:encore_sheets/app.dart';
import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/score_details/score_details_card.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/app_settings_card.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/widgets/import_popover.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools_menu.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import '../ensemble/shared_helpers.dart';
import 'reader_turns_helpers.dart';

/// Scores whose PDFs are missing from the library folder, or still
/// downloading: the rest of the app stays in reach.
void main() {
  late Directory dir;

  /// Scores with these titles, the PDFs of [without] deleted.
  Future<List<Score>> library(
    WidgetTester tester,
    List<String> titles, {
    required Set<int> without,
  }) async {
    dir = Directory.systemTemp.createTempSync('encore-no-pdf-');
    await tester.runAsync(() => AppStorage.locate(dir: dir));
    Library.shared = Library.sample();
    Library.shared.trashScores([for (final s in Library.shared.scores) s.id]);
    final scores = [for (final t in titles) addScore(t)];
    for (final i in without) {
      AppStorage.file(scores[i].file!).deleteSync();
    }
    Library.invalidateFiles();
    await tester.runAsync(() => Library.warmFiles(scores));
    return scores;
  }

  Future<void> open(WidgetTester tester, List<Score> scores) async {
    await pumpReader(tester, scores);
    // It looks for the PDF first.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await settleReader(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await closeReader(tester);
    // Files being written go on only as both clocks do.
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    PendingFiles.shared.replace(const []);
    AppStorage.reset();
    Library.shared = Library.sample();
    dir.deleteSync(recursive: true);
  }

  testWidgets('the library and Settings open with no PDF here at all', (
    tester,
  ) async {
    final scores = await library(tester, ['Waltz'], without: {0});
    await open(tester, scores);
    expect(find.text('The PDF of “Waltz” is missing'), findsOneWidget);
    // Nothing to go back to.
    expect(find.text('Back'), findsNothing);
    await tester.tap(find.text('Open library'));
    await settleReader(tester);
    expect(find.byType(ScoresPopover), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settleReader(tester);
    expect(find.byType(ScoresPopover), findsNothing);
    await tester.tap(find.byTooltip('More'));
    await settleReader(tester);
    await tester.dragUntilVisible(
      find.text('Settings'),
      find.descendant(
        of: find.byType(ReaderToolsMenu),
        matching: find.byType(ListView),
      ),
      const Offset(0, -200),
    );
    await settleReader(tester);
    await tester.tap(find.text('Settings'));
    await settleReader(tester);
    expect(find.byType(AppSettingsCard), findsOneWidget);
    await close(tester);
  });

  testWidgets('so do they when no PDF here opens', (tester) async {
    for (final titles in [
      ['Waltz'],
      ['Reel', 'Waltz'],
    ]) {
      final scores = await library(tester, titles, without: {});
      for (final s in scores) {
        void keepOpen() {}
        final document = scoreDocumentRef(s).resolveListenable()
          ..addListener(keepOpen)
          ..setError('damaged');
        addTearDown(() => document.removeListener(keepOpen));
      }
      await open(tester, [scores.last]);
      expect(find.text('“Waltz” won’t open'), findsOneWidget);
      await tester.tap(find.byTooltip('Annotate'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('“Waltz” won’t open'), findsNWidgets(2));
      await settleReader(tester);
      await tester.tap(find.text('Open library'));
      await settleReader(tester);
      expect(find.byType(ScoresPopover), findsOneWidget);
      expect(find.text('“Waltz” won’t open'), findsWidgets);
      await close(tester);
    }
  });

  testWidgets('so does the library while the PDF downloads', (tester) async {
    final scores = await library(tester, ['Waltz'], without: {0});
    PendingFiles.shared.replace([scores[0].file!]);
    await open(tester, scores);
    expect(find.text('Downloading “Waltz”'), findsOneWidget);
    await tester.tap(find.text('Open library'));
    await settleReader(tester);
    expect(find.byType(ScoresPopover), findsOneWidget);
    await close(tester);
  });

  testWidgets('marking up says why it stays shut', (tester) async {
    final scores = await library(tester, ['Waltz'], without: {0});
    await open(tester, scores);
    await tester.tap(find.byTooltip('Annotate'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('The PDF of “Waltz” is missing'), findsNWidgets(2));
    await settleReader(tester);
    await close(tester);
  });

  for (final action in [ReaderAction.markup, ReaderAction.display]) {
    testWidgets('so does ${action.name} from a key', (tester) async {
      InputBindings.shared.bind(action, LogicalKeyboardKey.f8);
      addTearDown(
        () => InputBindings.shared.unbind(action, LogicalKeyboardKey.f8),
      );
      final scores = await library(tester, ['Waltz'], without: {0});
      await open(tester, scores);
      await tester.sendKeyEvent(LogicalKeyboardKey.f8);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('The PDF of “Waltz” is missing'), findsNWidgets(2));
      // Nothing is on that a turn would have to end first.
      expect(find.byTooltip('Annotate'), findsOneWidget);
      await settleReader(tester);
      await close(tester);
    });
  }

  testWidgets('the app opens on a score whose PDF is here', (tester) async {
    final scores = await library(
      tester,
      ['Waltz', 'Reel', 'Jig'],
      without: {0, 2},
    );
    final lib = Library.shared..closeSetlist();
    for (final i in [1, 2, 0]) {
      lib.opened(scores[i].id);
    }
    Score home() => (homeScreen() as ReaderScreen).score;
    expect(home().title, 'Reel');
    final l = lib.saveSetlist(
      Setlist(id: 's', name: 'S', meta: '', scoreIds: [scores[0].id]),
    );
    lib.play(l.id, 1);
    expect(home().title, 'Reel');
    await close(tester);
  });

  testWidgets('Next and Previous score from a missing piece stay in the '
      'setlist', (tester) async {
    final scores = await library(
      tester,
      // By title, the library's next and previous would be others.
      ['Reel', 'Waltz', 'Jig', 'Xote'],
      without: {1, 3},
    );
    openPdf(scores[0], FakePdf(2));
    openPdf(scores[2], FakePdf(3));
    final hub = MidiHub.shared;
    final next = (bytes: [0xB0, 20, 127], device: 'Pedal');
    final previous = (bytes: [0xB0, 21, 127], device: 'Pedal');
    hub
      ..bind(ReaderAction.nextScore, MidiMessage.fromBytes(next.bytes))
      ..bind(ReaderAction.previousScore, MidiMessage.fromBytes(previous.bytes));
    addTearDown(() {
      hub.bindings
        ..[ReaderAction.nextScore] = []
        ..[ReaderAction.previousScore] = [];
    });
    Future<void> from(int slot, ({List<int> bytes, String device}) m) async {
      await pumpReader(tester, scores, slot: slot);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await settleReader(tester);
      expect(find.byType(ScoreView), findsNothing);
      hub.receive(m);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
    }

    await from(1, next);
    expect(readerView(tester).document.pages, hasLength(3));
    await closeReader(tester);
    await from(1, previous);
    expect(readerView(tester).document.pages, hasLength(2));
    await closeReader(tester);
    // Nothing after it: it stays, and says so.
    await from(3, next);
    expect(find.text('End of setlist'), findsOneWidget);
    expect(find.text('The PDF of “Xote” is missing'), findsOneWidget);
    await close(tester);
  });

  group('from a missing piece', () {
    /// Opens the setlist on its second piece, which is missing.
    Future<void> onMissing(WidgetTester tester) async {
      final scores = await library(
        tester,
        ['Reel', 'Waltz', 'Jig'],
        without: {1},
      );
      openPdf(scores[0], FakePdf(2));
      openPdf(scores[2], FakePdf(3));
      await pumpReader(tester, scores, slot: 1);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await settleReader(tester);
      expect(find.byType(ScoreView), findsNothing);
    }

    for (final (action, pages) in [
      (ReaderAction.next, 3),
      (ReaderAction.previous, 2),
      (ReaderAction.jumpOrTurn, 3),
      (ReaderAction.nextPiece, 3),
      (ReaderAction.previousPiece, 2),
    ]) {
      testWidgets('${action.name} goes on in the setlist', (tester) async {
        InputBindings.shared.bind(action, LogicalKeyboardKey.f8);
        addTearDown(
          () => InputBindings.shared.unbind(action, LogicalKeyboardKey.f8),
        );
        await onMissing(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.f8);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(readerView(tester).document.pages, hasLength(pages));
        await close(tester);
      });
    }

    testWidgets('turns stay on it with Flip between scores off, and say why', (
      tester,
    ) async {
      GeneralSettings.shared.flip = FlipScores.off;
      addTearDown(() => GeneralSettings.shared.flip = FlipScores.setlists);
      await onMissing(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('The PDF of “Waltz” is missing'), findsNWidgets(2));
      await settleReader(tester);
      await close(tester);
    });
  });

  /// Runs [act] with a dialog over the reader. It opens [there], but only once the dialog has gone.
  Future<void> opensOnceInFront(
    WidgetTester tester,
    Score there,
    void Function() act,
  ) async {
    Score shown() => tester
        .widget<ReaderScreen>(find.byType(ReaderScreen, skipOffstage: false))
        .score;
    final here = shown();
    showDialog<void>(
      context: tester.element(find.byType(ReaderScreen)),
      builder: (_) => const Dialog(child: Text('settings')),
    ).ignore();
    await settleReader(tester);
    act();
    await settleReader(tester);
    expect(find.text('settings'), findsOneWidget);
    expect(shown().id, here.id);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settleReader(tester);
    expect(shown().id, there.id);
  }

  testWidgets("an imported score opens once another file's dialog has gone", (
    tester,
  ) async {
    final scores = await library(tester, ['Waltz', 'Reel'], without: {0, 1});
    await open(tester, [scores.first]);
    // The menu asks whether there's a network.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (_) async => null,
    );
    await tester.tap(find.byTooltip('Import'));
    await settleReader(tester);
    final menu = tester.widget<ImportPopover>(find.byType(ImportPopover));
    await opensOnceInFront(
      tester,
      scores.last,
      () => menu.onOpen(scores.last, details: false),
    );
    await close(tester);
  });

  testWidgets('a score made from an earlier version opens once in front', (
    tester,
  ) async {
    final scores = await library(tester, ['Waltz', 'Reel'], without: {0, 1});
    await open(tester, [scores.first]);
    await tester.pumpWidget(
      LocalizedApp(
        key: UniqueKey(),
        home: ReaderScreen(score: scores.first, details: true),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await settleReader(tester);
    final card = tester.widget<ScoreDetailsCard>(find.byType(ScoreDetailsCard));
    await opensOnceInFront(
      tester,
      scores.last,
      () => card.fileActions.onOpenScore!(scores.last),
    );
    await close(tester);
  });

  testWidgets('a setlist opens on its next piece whose PDF is here', (
    tester,
  ) async {
    final scores = await library(
      tester,
      ['Waltz', 'Reel', 'Jig'],
      without: {0, 2},
    );
    final [waltz, reel, jig] = [for (final s in scores) s.id];
    final lib = Library.shared..closeSetlist();
    Setlist save(List<int> ids) =>
        lib.saveSetlist(Setlist(id: 's', name: 'S', meta: '', scoreIds: ids));
    // Slots count the pieces passed over, and one there twice.
    final l = save([waltz, reel, jig, reel, jig]);
    expect(l.firstEntry!.slot, 1);
    expect(l.resumeEntry!.slot, 1);
    lib.play(l.id, 3);
    expect(l.resumeEntry!.slot, 3);
    // None after it: the last before it.
    lib.play(l.id, 5);
    expect(l.resumeEntry!.slot, 3);
    // None at all: where it was left, which says so.
    final none = save([waltz, jig]);
    lib.play(none.id, 2);
    expect(none.resumeEntry!.slot, 1);
    expect(none.firstEntry!.slot, 0);
    await close(tester);
  });
}
