import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/pdf/page_shapes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

class _Document extends Fake implements PdfDocument {
  _Document(this.pages);
  @override
  final List<PdfPage> pages;
}

class _Page extends Fake implements PdfPage {
  _Page(this.width, this.height, {this.isLoaded = true});
  @override
  final double width;
  @override
  final double height;
  @override
  final bool isLoaded;
}

void main() {
  setUp(PageShapes.reset);

  test('remembers page shapes once every page is measured', () {
    const score = Score(id: 3, title: 'Etude', file: 'scores/3.pdf');
    expect(PageShapes.of(score), isNull);
    // Still being measured: nothing to remember yet.
    PageShapes.remember(
      score,
      _Document([_Page(600, 800), _Page(800, 600, isLoaded: false)]),
    );
    expect(PageShapes.of(score), isNull);
    PageShapes.remember(score, _Document([_Page(600, 800), _Page(800, 600)]));
    expect(PageShapes.of(score), [0.75, 800 / 600]);
  });

  test('a replaced PDF is not known until measured again', () {
    const score = Score(id: 4, title: 'Waltz', file: 'scores/4.pdf');
    PageShapes.remember(score, _Document([_Page(600, 800)]));
    const replaced = Score(id: 4, title: 'Waltz', file: 'scores/4-b.pdf');
    expect(PageShapes.of(replaced), isNull);
  });

  test("a page edit forgets a score's shapes, and its pieces'", () {
    final lib = Library.shared = Library.sample();
    final book = lib.scores.first;
    final piece = lib.addItem(book, title: 'Song', from: 0, to: 0);
    void measure() {
      for (final s in [book, piece]) {
        PageShapes.remember(s, _Document([_Page(600, 800)]));
        expect(PageShapes.of(s), [0.75]);
      }
    }

    measure();
    // The file keeps its name.
    lib.stampSections(book.id, [ScoreSection.document]);
    expect(PageShapes.of(book), isNull);
    expect(PageShapes.of(piece), isNull);

    measure();
    lib.update(lib.byId(piece.id).copyWith(from: 1, to: 1));
    expect(PageShapes.of(piece), isNull);
    expect(PageShapes.of(book), [0.75]);
  });
}
