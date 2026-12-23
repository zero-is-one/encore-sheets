import 'dart:typed_data';

import 'package:encore_sheets/core/library/earlier_versions.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/backup/widgets/inline_confirm.dart';
import 'package:encore_sheets/features/pages/page_editor_actions.dart';
import 'package:encore_sheets/features/trash/trash.dart';
import 'package:encore_sheets/features/trash/trash_card.dart';
import 'package:encore_sheets/features/trash/widgets/trash_entry_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('explains itself; Recover, then Empty Trash asks first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final toasts = <String>[];
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: TrashCard(onClose: () {}, onToast: toasts.add),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.textContaining('instead of being erased'), findsOneWidget);
    expect(find.text('Gnossienne No. 1'), findsOneWidget);

    await tester.tap(find.text('Recover').first);
    await tester.pump();
    expect(find.text('Gnossienne No. 1'), findsNothing);
    expect(toasts, ['Recovered Gnossienne No. 1']);

    await tester.tap(find.text('Empty Trash'));
    await tester.pump();
    expect(find.textContaining("can't be undone"), findsOneWidget);
    await tester.tap(find.text('Empty Trash'));
    await tester.pump();
    expect(find.text('Trash is empty'), findsOneWidget);
    expect(Trash.shared.items, isEmpty);
  });

  testWidgets('a large delete: in order, and only rows in view are built', (
    tester,
  ) async {
    final lib = Library.shared;
    lib.batch(() {
      for (var i = 0; i < 300; i++) {
        lib.add(
          Score(
            id: 9000 + i,
            uid: 'u$i',
            title: 'Score $i',
            composer: '',
            pages: 1,
          ),
        );
      }
    });
    lib.trashScores([for (var i = 0; i < 300; i++) 9000 + i]);
    List<String> titles() => [
      for (final e in Trash.shared.entries.take(300))
        if (e case (score: final Score s, daysAgo: _, daysLeft: _)) s.title,
    ];
    // Added one after another, each in front.
    expect(titles().take(300), [for (var i = 299; i >= 0; i--) 'Score $i']);

    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(body: TrashCard(onClose: () {})),
      ),
    );
    expect(find.byType(TrashEntryRow).evaluate().length, lessThan(30));
    expect(find.text('Score 299'), findsOneWidget);
    await tester.tap(find.text('Recover').first);
    await tester.pump();
    expect(find.text('Score 299'), findsNothing);
    expect(titles().first, 'Score 298');
    // The last of them and Empty Trash are still reached.
    await tester.scrollUntilVisible(
      find.text('Score 0'),
      1000,
      maxScrolls: 100,
    );
    await tester.scrollUntilVisible(find.text('Empty Trash'), 200);
  });

  testWidgets('Delete on a row asks, then erases just that one', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final lib = Library.shared;
    final l = lib.setlists.first;
    lib.deleteSetlist(l.id);
    final before = Trash.shared.items.length;
    final toasts = <String>[];
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: TrashCard(onClose: () {}, onToast: toasts.add),
        ),
      ),
    );
    final confirm = find.descendant(
      of: find.byType(InlineConfirm),
      matching: find.text('Delete'),
    );
    Finder deleteOn(String title) => find.descendant(
      of: find.ancestor(of: find.text(title), matching: find.byType(Row)).first,
      matching: find.text('Delete'),
    );

    await tester.tap(deleteOn('Gnossienne No. 1'));
    await tester.pump();
    expect(find.textContaining('Erase “Gnossienne No. 1” for good'), findsOne);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(Trash.shared.items, hasLength(before));

    await tester.tap(deleteOn('Gnossienne No. 1'));
    await tester.pump();
    await tester.tap(confirm);
    await tester.pump();
    expect(toasts, ['Erased Gnossienne No. 1']);
    expect(find.text('Gnossienne No. 1'), findsNothing);
    expect(Trash.shared.items, hasLength(before - 1));
    expect(lib.isTrashed(lib.scores.first.id), isFalse);
    expect(lib.trashedSetlists, hasLength(1), reason: 'the rest stays');

    await tester.tap(deleteOn(l.name));
    await tester.pump();
    await tester.tap(confirm);
    await tester.pump();
    expect(lib.trashedSetlists, isEmpty);
    expect(lib.setlistById(l.id), isNull);
    expect(Trash.shared.items, hasLength(before - 1));
  });

  testWidgets('lists deleted setlists among the scores, newest first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final lib = Library.shared;
    final l = lib.setlists.first;
    lib.deleteSetlist(l.id);
    final toasts = <String>[];
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: TrashCard(onClose: () {}, onToast: toasts.add),
        ),
      ),
    );
    expect(find.text('Setlist · deleted today · 30 days left'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(l.name)).dy,
      lessThan(tester.getTopLeft(find.text('Gnossienne No. 1')).dy),
    );
    await tester.tap(find.text('Empty Trash'));
    await tester.pump();
    expect(
      find.textContaining('Delete 2 scores and 1 setlist for good?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pump();

    await tester.tap(find.text('Recover').first);
    await tester.pump();
    expect(toasts, ['Recovered ${l.name}']);
    expect(lib.setlistById(l.id), isNotNull);

    lib.deleteSetlist(l.id);
    Trash.shared.empty();
    expect(lib.trashedSetlists, isEmpty);
    expect(lib.setlistById(l.id), isNull);
  });

  testWidgets('an earlier version stays put while the pages are changed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(820, 1180);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final versions = EarlierVersions.shared;
    addTearDown(versions.clear);
    final score = Library.shared.scores.first;
    await versions.keep(
      score,
      pdf: Uint8List(8),
      ink: const {},
      marks: const {},
    );
    final kept = versions.all.single.id;
    pagesInHand.add(score.id);
    addTearDown(pagesInHand.clear);
    final toasts = <String>[];
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: TrashCard(onClose: () {}, onToast: toasts.add),
        ),
      ),
    );
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Restore').first);
      await tester.pumpAndSettle();
    }
    // Real work (opening PDFs) between frames.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    expect(toasts, isEmpty);
    expect(versions.all.single.id, kept);
    expect(pagesInHand, {score.id});
    await tester.pump(const Duration(minutes: 1));
  });

  for (final size in const [Size(420, 900), Size(820, 1180), Size(1180, 820)]) {
    testWidgets('an earlier version: Restore asks first, Open as a separate '
        'score, Delete, at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final versions = EarlierVersions.shared;
      addTearDown(versions.clear);
      final score = Library.shared.scores.first;
      Future<void> keep() => versions.keep(
        score,
        pdf: Uint8List(8),
        ink: const {},
        marks: const {},
      );
      await keep();
      final toasts = <String>[];
      final opened = <Score>[];
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: TrashCard(
              onClose: () {},
              onToast: toasts.add,
              onOpen: opened.add,
            ),
          ),
        ),
      );
      Future<void> tap(String text) async {
        await tester.ensureVisible(find.text(text).first);
        await tester.tap(find.text(text).first);
        await tester.pumpAndSettle();
      }

      // Real work (opening PDFs) between frames.
      Future<void> until(bool Function() done) async {
        for (var i = 0; i < 200 && !done(); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
      }

      expect(
        find.text('Earlier version · ${score.pages} pages'),
        findsOneWidget,
      );
      // Beside the deleted scores, which keep their own button.
      expect(find.text('Recover'), findsNWidgets(2));

      await tap('Restore');
      expect(find.textContaining('Markings made since'), findsOneWidget);
      expect(toasts, isEmpty);
      await tap('Restore');
      await until(() => toasts.isNotEmpty);
      expect(toasts.single, startsWith('Restored the earlier version of'));
      expect(versions.all, hasLength(1), reason: 'the one it replaced');

      await tap('Open as a separate score');
      await until(() => opened.isNotEmpty);
      expect(opened.single.title, '${score.title} (earlier version)');

      await tap('Delete');
      expect(versions.all, hasLength(1));
      await tap('Delete');
      expect(versions.all, isEmpty);

      // Its score deleted: no Restore, but it still opens by itself.
      await keep();
      Library.shared.trashScores([score.id]);
      await tester.pumpAndSettle();
      expect(find.text('Restore'), findsNothing);
      expect(find.textContaining('Recover it first'), findsOneWidget);

      await tap('Empty Trash');
      expect(find.textContaining('and 1 earlier version'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
