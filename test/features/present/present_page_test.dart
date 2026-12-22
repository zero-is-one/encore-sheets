import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/features/present/present_page.dart';
import 'package:encore_sheets/features/present/present_view.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

void main() {
  test('a page goes over the channel and back', () {
    const p = PresentPage(
      page: 4,
      asset: 'assets/test_scores/a.pdf',
      twoUp: true,
      paper: Paper.sepia,
    );
    expect(PresentPage.fromMap(p.toMap()), p);
    expect(p.source, 'asset:assets/test_scores/a.pdf');
  });

  test("the next setlist piece's page beside it goes along", () {
    const p = PresentPage(
      page: 7,
      path: '/scores/a.pdf',
      twoUp: true,
      beside: PresentPage(page: 0, path: '/scores/b.pdf'),
    );
    expect(PresentPage.fromMap(p.toMap()), p);
    expect(PresentPage.fromMap(p.toMap())?.beside?.source, '/scores/b.pdf');
  });

  test('an edited PDF is another document, on the second screen too', () {
    addTearDown(() => Library.shared = Library.sample());
    final score = Library.shared.scores.first;
    final before = PresentPage.of(score, 1);
    Library.bumpRevision(score.id);
    final after = PresentPage.of(score, 1);
    expect(after, isNot(before));
    expect(after.source, isNot(before.source));
    expect(PresentPage.fromMap(after.toMap()), after);
    // From a sender that doesn't say.
    final old = after.toMap()..remove('revision');
    expect(PresentPage.fromMap(old)?.revision, 0);
  });

  testWidgets('the second screen opens an edited PDF again', (tester) async {
    Future<Object?> shown(int revision) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        PresentView.channel.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(
            'show',
            PresentPage(page: 0, path: 'a.pdf', revision: revision).toMap(),
          ),
        ),
        (_) {},
      );
      await tester.pump();
      return tester
          .widget<PdfDocumentViewBuilder>(find.byType(PdfDocumentViewBuilder))
          .documentRef
          .key;
    }

    await tester.pumpWidget(const PresentView());
    final before = await shown(1);
    expect(await shown(1), before);
    expect(await shown(2), isNot(before));
  });

  test('anything else is no page', () {
    expect(PresentPage.fromMap(null), isNull);
    expect(PresentPage.fromMap({'page': 'x'}), isNull);
    expect(
      PresentPage.fromMap({'page': 1, 'paper': 'plaid'})?.paper,
      Paper.white,
    );
  });

  test("a piece's last page doesn't show with the book's next", () {
    const piece = Score(id: 990, title: 'Song', parent: 'book', from: 4, to: 6);
    final first = PresentPage.of(piece, 0, twoUp: true);
    expect((first.page, first.twoUp), (4, true));
    final last = PresentPage.of(piece, 2, twoUp: true);
    expect((last.page, last.twoUp), (6, false));
    // The setlist's next piece shares it.
    final next = PresentPage.of(piece, 0);
    expect(PresentPage.of(piece, 2, twoUp: true, beside: next).twoUp, isTrue);
    const whole = Score(id: 991, title: 'Sonata', pages: 3);
    expect(PresentPage.of(whole, 1, twoUp: true).twoUp, isTrue);
  });
}
