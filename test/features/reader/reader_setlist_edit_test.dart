import 'dart:async';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/reader/browse/score_list_row.dart';
import 'package:encore_sheets/features/reader/open_reader.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/setlist_dropdown/setlist_dropdown.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/widgets/reader_popover_layer.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_screen.dart';
import 'package:encore_sheets/features/share/share_card.dart';
import 'package:encore_sheets/features/trash/trash_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/localized_app.dart';

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

/// A page that never finishes drawing.
class _Page extends Fake implements PdfPage {
  @override
  double get width => 600;
  @override
  double get height => 800;
  @override
  bool get isLoaded => true;
  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      switch (invocation.memberName) {
        #render => Completer<PdfImage?>().future,
        #loadLinks => Future<List<PdfLink>>.value(const []),
        _ => super.noSuchMethod(invocation),
      };
}

final _document = _Document();

class _Document extends Fake implements PdfDocument {
  @override
  final List<PdfPage> pages = [for (var i = 0; i < 10; i++) _Page()];
  @override
  Stream<PdfDocumentEvent> get events => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

/// Changing the open setlist's running order from the title dropdown, then
/// opening the setlist editor from it: the reader waits under the editor
/// and reads the new order once it's back. Reloading sooner, it took the
/// editor's place and left the old reader alive under the new one, putting
/// its own score back over whatever was opened next.
void main() {
  late Setlist setlist;
  late List<Score> pieces;
  late Score loose;

  List<ReaderScreen> readers(WidgetTester tester) => tester
      .widgetList<ReaderScreen>(find.byType(ReaderScreen, skipOffstage: false))
      .toList();

  /// What the one reader shows now.
  ReaderPopoverContext reading(WidgetTester tester) {
    expect(readers(tester), hasLength(1));
    return tester
        .widget<ReaderPopoverLayer>(find.byType(ReaderPopoverLayer))
        .at;
  }

  // Not pumpAndSettle: the reader can keep a frame scheduled.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Opens the setlist's second piece on page 8.
  Future<void> openReader(WidgetTester tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Popovers are built ahead when idle; waiting for that, the test's
    // clock would never move on.
    final strategy = tester.binding.schedulingStrategy;
    tester.binding.schedulingStrategy = ({
      required priority,
      required scheduler,
    }) => true;
    addTearDown(() => tester.binding.schedulingStrategy = strategy);
    ReaderOnboarding.gestureGuideSeen = true;
    ReaderTabs.shared.reset();
    Library.shared = Library.sample();
    setlist = sampleSetlists.first;
    pieces = setlist.scores;
    loose = sampleScores.firstWhere((s) => !setlist.scoreIds.contains(s.id));
    void keepOpen() {}
    for (final s in [...pieces, loose]) {
      final document = scoreDocumentRef(s).resolveListenable()
        ..addListener(keepOpen)
        ..setDocument(_document);
      addTearDown(() => document.removeListener(keepOpen));
    }
    await tester.pumpWidget(
      LocalizedApp(
        home: ReaderScreen(
          score: pieces[1],
          setlist: setlist,
          setlistSlot: 1,
          page: 7,
        ),
      ),
    );
    await settle(tester);
  }

  /// [openReader], with the title dropdown open.
  Future<void> openDropdown(WidgetTester tester) async {
    await openReader(tester);
    await tester.tap(find.text(pieces[1].title).first);
    await settle(tester);
    expect(find.byType(SetlistDropdown), findsOneWidget);
  }

  /// [openDropdown], then reverses the order and taps Edit setlist.
  Future<void> reorderThenEdit(WidgetTester tester) async {
    await openDropdown(tester);
    Library.shared.saveSetlist(
      setlist.copyWith(scoreIds: setlist.scoreIds.reversed.toList()),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Edit setlist'));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  }

  testWidgets('the editor stays open, over the one reader', (tester) async {
    await reorderThenEdit(tester);
    expect(find.byType(SetlistEditorScreen), findsOneWidget);
    expect(readers(tester), hasLength(1));
    await close(tester);
  });

  testWidgets('Delete in the dropdown moves the setlist to the Trash, which '
      'the toast opens', (tester) async {
    await openDropdown(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(SetlistDropdown),
        matching: find.byTooltip('More for this setlist'),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Delete setlist'));
    await settle(tester);
    expect(find.text('Moved 1 setlist to Trash'), findsOneWidget);
    expect(Library.shared.isSetlistTrashed(setlist.id), isTrue);

    await tester.tap(find.text('Open Trash'));
    await settle(tester);
    expect(find.byType(TrashCard), findsOneWidget);
    await tester.tap(find.text('Recover').first);
    await settle(tester);
    expect(Library.shared.setlistById(setlist.id), isNotNull);
    await close(tester);
  });

  testWidgets('pieces Undo puts back after the dropdown shut are read again', (
    tester,
  ) async {
    await openReader(tester);
    final undone = setlist.copyWith(
      scoreIds: setlist.scoreIds.reversed.toList(),
    );
    Library.shared.saveSetlist(undone);
    await settle(tester);
    final back = reading(tester);
    expect(back.score.id, pieces[1].id);
    expect(back.setlist!.scoreIds, undone.scoreIds);
    await close(tester);
  });

  testWidgets('back from the editor, the new order is read and other scores '
      'open', (tester) async {
    await reorderThenEdit(tester);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle(tester);
    expect(find.byType(SetlistEditorScreen), findsNothing);
    final back = reading(tester);
    expect(back.score.id, pieces[1].id);
    expect(back.page, 7);
    expect(back.setlist!.scoreIds, setlist.scoreIds.reversed);

    // A score outside the setlist, then the setlist from its first score.
    replaceReader(tester.element(find.byType(Scaffold).last), loose);
    await settle(tester);
    expect(readers(tester).single.score.id, loose.id);

    replaceReader(
      tester.element(find.byType(Scaffold).last),
      pieces.last,
      setlist: Library.shared.setlistById(setlist.id),
      setlistSlot: 0,
    );
    await settle(tester);
    expect(readers(tester).single.score.id, pieces.last.id);
    expect(ReaderTabs.shared.current!.scoreId, pieces.last.id);
    await close(tester);
  });

  testWidgets('left through Share, the new order is read once the Share card '
      'shuts', (tester) async {
    await openReader(tester);
    // As the Setlists popover's Edit details does: the title dropdown,
    // which reports edits itself, was never open.
    tester
        .widget<ReaderPopoverLayer>(find.byType(ReaderPopoverLayer))
        .does
        .onEditSetlist(setlist);
    await settle(tester);
    final edited = Library.shared.saveSetlist(
      setlist.copyWith(scoreIds: setlist.scoreIds.reversed.toList()),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .pop(
          SetlistEditorResult(
            action: SetlistEditorAction.share,
            setlist: edited,
          ),
        );
    await settle(tester);
    expect(find.byType(ShareCard), findsOneWidget);
    expect(reading(tester).setlist!.scoreIds, setlist.scoreIds);

    tester.widget<ShareCard>(find.byType(ShareCard)).onClose();
    await settle(tester);
    expect(find.byType(ShareCard), findsNothing);
    final back = reading(tester);
    expect(back.score.id, pieces[1].id);
    expect(back.setlist!.scoreIds, setlist.scoreIds.reversed);
    await close(tester);
  });

  /// Taps [item] in the ⋯ menu of the piece being read.
  Future<void> openPieceMenu(WidgetTester tester, String item) async {
    final row = find.ancestor(
      of: find.text('OPEN'),
      matching: find.byType(ScoreListRow),
    );
    await tester.tap(
      find.descendant(of: row, matching: find.byTooltip('More')),
    );
    await settle(tester);
    await tester.tap(find.text(item));
    await settle(tester);
  }

  List<int> saved() => Library.shared.setlistById(setlist.id)!.scoreIds;

  testWidgets('deleting the piece being read goes on to the next, and Undo '
      'puts it back', (tester) async {
    await openDropdown(tester);
    await openPieceMenu(tester, 'Delete');
    expect(Library.shared.isTrashed(pieces[1].id), isTrue);
    // It keeps its place, for when it's recovered.
    expect(saved(), setlist.scoreIds);
    var at = reading(tester);
    expect(at.score.id, pieces[2].id);
    expect(at.setlistSlot, 2);
    expect(at.page, 0);
    expect(find.byType(SetlistDropdown), findsNothing);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(Library.shared.isTrashed(pieces[1].id), isFalse);
    expect(saved(), setlist.scoreIds);
    at = reading(tester);
    expect(at.score.id, pieces[2].id);
    expect(at.setlistSlot, 2);
    await close(tester);
  });

  testWidgets('pieces deleted elsewhere are turned past, the open one once '
      'it is left, and come back when recovered', (tester) async {
    await openReader(tester);
    Future<void> turn(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await settle(tester);
    }

    Library.shared.trashScores([pieces[1].id, pieces[2].id]);
    await settle(tester);
    expect(reading(tester).score.id, pieces[1].id);
    expect(reading(tester).page, 7);
    for (var i = 0; i < 3; i++) {
      await turn(LogicalKeyboardKey.pageDown);
    }
    expect(reading(tester).score.id, pieces[3].id);
    expect(reading(tester).setlistSlot, 3);
    await turn(LogicalKeyboardKey.pageUp);
    expect(reading(tester).score.id, pieces[0].id);

    Library.shared.recover(pieces[1].id);
    await settle(tester);
    await turn(LogicalKeyboardKey.pageDown);
    expect(reading(tester).score.id, pieces[1].id);
    expect(reading(tester).setlistSlot, 1);
    expect(saved(), setlist.scoreIds);
    await close(tester);
  });

  testWidgets('removing selected pieces, the one being read among them, goes '
      'on to the next left', (tester) async {
    await openDropdown(tester);
    final dropdown = find.byType(SetlistDropdown);
    Future<void> tap(Finder f) async {
      await tester.tap(find.descendant(of: dropdown, matching: f));
      await settle(tester);
    }

    await tap(find.byTooltip('Select'));
    for (final i in [0, 1, 2]) {
      await tap(find.text(pieces[i].title));
    }
    await tap(find.text('Remove'));
    expect(saved(), setlist.scoreIds.skip(3));
    final at = reading(tester);
    expect(at.score.id, pieces[3].id);
    expect(at.setlistSlot, 0);
    expect(Library.shared.isTrashed(pieces[1].id), isFalse);
    await tester.pump(const Duration(seconds: 8));
    await close(tester);
  });

  testWidgets('removing the last piece goes back to the one before', (
    tester,
  ) async {
    await openDropdown(tester);
    Library.shared.saveSetlist(
      setlist.copyWith(scoreIds: [pieces[0].id, pieces[1].id]),
    );
    await settle(tester);
    await openPieceMenu(tester, 'Remove from setlist');
    expect(saved(), [pieces[0].id]);
    expect(reading(tester).score.id, pieces[0].id);
    await tester.pump(const Duration(seconds: 8));
    await close(tester);
  });

  testWidgets('with no other piece, a removed one is read on its own and a '
      'deleted one makes way for the library', (tester) async {
    for (final item in ['Remove from setlist', 'Delete']) {
      await openDropdown(tester);
      Library.shared.saveSetlist(setlist.copyWith(scoreIds: [pieces[1].id]));
      await settle(tester);
      await openPieceMenu(tester, item);
      expect(Library.shared.setlistById(setlist.id)!.scores, isEmpty);
      final at = reading(tester);
      expect(at.setlist, isNull);
      if (item == 'Delete') {
        expect(at.score.id, isNot(pieces[1].id));
        expect(Library.shared.isTrashed(pieces[1].id), isTrue);
      } else {
        expect(at.score.id, pieces[1].id);
        expect(at.page, 7);
      }
      await tester.pump(const Duration(seconds: 8));
      await close(tester);
    }
  });
}
