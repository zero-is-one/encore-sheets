import 'dart:async';

import 'package:encore_sheets/core/pdf/page_shapes.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/score_view/page_turn_math.dart';
import 'package:encore_sheets/features/reader/setlist/document_window.dart';
import 'package:encore_sheets/features/reader/setlist/page_sequence.dart';
import 'package:encore_sheets/features/reader/setlist/setlist_pieces.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

class _Doc extends Fake implements PdfDocument {
  _Doc(int count) : pages = List.generate(count, (_) => _Page());
  @override
  final List<PdfPage> pages;
}

class _Page extends Fake implements PdfPage {
  @override
  double get width => 600;
  @override
  double get height => 800;
  @override
  bool get isLoaded => true;
}

class _SharedPdf extends Fake implements PdfDocumentListenable {
  final listeners = <void Function()>{};
  @override
  PdfDocument? document;
  @override
  Object? get error => null;
  @override
  void Function() addListener(void Function() listener) {
    listeners.add(listener);
    return () => removeListener(listener);
  }

  @override
  void removeListener(void Function() listener) {
    listeners.remove(listener);
    if (listeners.isEmpty) document = null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #load) {
      document ??= _Doc(3);
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

class _Pieces extends SetlistPieces {
  _Pieces(super.setlist);
  final pdf = _SharedPdf();
  @override
  PdfDocumentListenable resolve(Score score) => pdf;
}

/// A PDF that opens when told to.
class _SlowPdf extends _SharedPdf {
  final opened = Completer<void>();

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #load) return super.noSuchMethod(invocation);
    return opened.future.then((_) {
      if (listeners.isNotEmpty) document = _Doc(3);
    });
  }
}

/// A PDF that fails to open until it's tried again.
class _FailingPdf extends _SharedPdf {
  @override
  Object? error = 'broken';

  @override
  dynamic noSuchMethod(Invocation invocation) => invocation.memberName == #load
      ? Future<PdfDownloadReport?>.value()
      : super.noSuchMethod(invocation);

  void retried() {
    error = null;
    document = _Doc(3);
    for (final l in [...listeners]) {
      l();
    }
  }
}

/// Twenty entries, of which the second is a PDF of its own ([second]).
class _TwoPdfs extends _Pieces {
  _TwoPdfs(this.second, Library lib)
    : super(
        Setlist(
          id: 'two',
          name: 'Two',
          meta: '',
          scoreIds: [
            lib.scores.first.id,
            lib.scores.last.id,
            ...List.filled(18, lib.scores.first.id),
          ],
        ),
      );
  final _SharedPdf second;
  @override
  PdfDocumentListenable resolve(Score score) =>
      score.id == scores[1].id ? second : pdf;
}

void main() {
  testWidgets('a jump while a turn waits for a piece leaves it whole', (
    tester,
  ) async {
    final lib = Library.shared = Library.sample();
    addTearDown(() {
      PageShapes.reset();
      Library.shared = Library.sample();
    });
    final second = _SlowPdf();
    final pieces = _TwoPdfs(second, lib)..focus(0);
    await tester.pump();
    final waiting = pieces.ensureAvailable(1);
    pieces.focus(15);
    await tester.pump();
    second.opened.complete();
    await waiting;
    expect(pieces.documentAt(1), isNull);
    expect(pieces.failed(1), isFalse);
    pieces.focus(1);
    await tester.pump();
    expect(pieces.pagesIn(1), 3);
    pieces.dispose();
  });

  testWidgets('a piece that opens when tried again counts', (tester) async {
    final lib = Library.shared = Library.sample();
    addTearDown(() {
      PageShapes.reset();
      Library.shared = Library.sample();
    });
    final second = _FailingPdf();
    final pieces = _TwoPdfs(second, lib)..focus(0);
    await tester.pump();
    expect(pieces.failed(1), isTrue);
    pieces.focus(1);
    await tester.pump();
    expect((pieces.failed(1), pieces.pagesIn(1)), (true, 0));
    second.retried();
    expect((pieces.failed(1), pieces.pagesIn(1)), (false, 3));
    pieces.dispose();
  });

  testWidgets('a quick reversal retains warm PDFs until memory pressure', (
    tester,
  ) async {
    final lib = Library.shared = Library.sample();
    final pieces = _Pieces(
      Setlist(
        id: 'reversal',
        name: 'Reversal',
        meta: '',
        scoreIds: List.filled(60, lib.scores.first.id),
      ),
    );
    addTearDown(() {
      PageShapes.reset();
      Library.shared = Library.sample();
    });
    pieces.focus(0);
    await tester.pump();
    pieces.focus(1);
    await tester.pump();
    expect(pieces.documentAt(4), isNotNull);
    pieces.focus(0);
    await tester.pump();
    expect(pieces.documentAt(4), isNotNull);
    expect(pieces.pdf.listeners.length, lessThanOrEqualTo(8));
    pieces.didHaveMemoryPressure();
    expect(pieces.documentAt(4), isNull);
    expect(pieces.pdf.listeners.length, 3);
    pieces.dispose();
  });

  testWidgets('evicting a repeat keeps the other occurrence alive', (
    tester,
  ) async {
    final lib = Library.shared = Library.sample();
    final id = lib.scores.first.id;
    final pieces = _Pieces(
      Setlist(
        id: 'repeat',
        name: 'Repeat',
        meta: '',
        scoreIds: List.filled(5, id),
      ),
    );
    addTearDown(() {
      PageShapes.reset();
      Library.shared = Library.sample();
    });
    pieces.focus(0);
    await tester.pump();
    expect(pieces.pdf.listeners.length, 4);
    pieces.focus(4);
    await tester.pump();
    expect(pieces.documentAt(0), isNull);
    expect(pieces.documentAt(2), isNotNull);
    expect(pieces.pdf.listeners.length, 3);
    pieces.pdf.document = null;
    await pieces.ensureAvailable(2);
    expect(pieces.documentAt(2), isNotNull);
    pieces.dispose();
    expect(pieces.pdf.listeners, isEmpty);
  });

  testWidgets('seek retains page counts and repeated slots without open PDFs', (
    tester,
  ) async {
    final lib = Library.shared = Library.sample();
    addTearDown(() {
      PageShapes.reset();
      Library.shared = Library.sample();
    });
    final a = lib.scores.first;
    final b = lib.scores.last;
    PageShapes.remember(a, _Doc(3));
    PageShapes.remember(b, _Doc(1));
    final pieces = SetlistPieces(
      Setlist(
        id: 'concert',
        name: 'Concert',
        meta: '',
        scoreIds: [a.id, b.id, a.id],
      ),
    );
    addTearDown(pieces.dispose);
    expect(pieces.ready, isTrue);
    expect(pieces.documentAt(0), isNull);
    expect(pieces.pageCount, 7);
    expect(pieces.locate(3), (piece: 1, page: 0));
    expect(pieces.locate(5), (piece: 2, page: 1));
  });

  test('the PDF window follows travel and shrinks on memory pressure', () {
    List<int> window(int dir, {bool idle = false, bool pressure = false}) =>
        documentWindow(
          current: 40,
          length: 60,
          direction: dir,
          failed: (i) => i == 41,
          idle: idle,
          pressure: pressure,
        );
    expect(window(1), [42, 39, 43, 38, 44]);
    expect(window(-1), [39, 42, 38, 43, 37]);
    expect(window(1, idle: true), [42, 39, 43, 38, 44, 37, 45]);
    expect(window(-1, idle: true, pressure: true), [39, 42, 38, 43]);
  });
  test('a cold destination is pending, not skipped as a broken PDF', () {
    expect(
      movePages(
        from: (piece: 0, page: 2),
        delta: 2,
        length: 4,
        count: (i) => i == 0
            ? 3
            : i == 1
            ? 0
            : null,
      ),
      (piece: 2, page: 1),
    );
  });

  test('alternate sides retain their side across odd-length entries', () {
    expect(spreadPages(0, 3, alternate: true, offset: true), [1, 0]);
    expect(spreadPages(1, 3, alternate: true, offset: true), [1, 2]);
    expect(spreadPages(0, 3, alternate: true), [0, 1]);
  });

  for (final lengths in [
    [3, 1, 3, 1, 2],
    [1, 1, 1, 1],
    [1, 0, 1, 0, 2],
    [2, 1, 2],
  ]) {
    for (final step in [1, 2]) {
      test('turn by $step across $lengths in both directions', () {
        final pages = [
          for (final (i, n) in lengths.indexed)
            for (var p = 0; p < n; p++) (piece: i, page: p),
        ];
        for (final (index, from) in pages.indexed) {
          for (final delta in [step, -step]) {
            final at = index + delta;
            expect(
              movePages(
                from: from,
                delta: delta,
                length: lengths.length,
                count: (i) => lengths[i],
              ),
              at < 0 || at >= pages.length ? null : pages[at],
            );
          }
        }
      });
    }
  }
}
