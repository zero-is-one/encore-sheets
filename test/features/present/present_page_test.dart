import 'package:encore_sheets/features/present/present_page.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter_test/flutter_test.dart';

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

  test('anything else is no page', () {
    expect(PresentPage.fromMap(null), isNull);
    expect(PresentPage.fromMap({'page': 'x'}), isNull);
    expect(
      PresentPage.fromMap({'page': 1, 'paper': 'plaid'})?.paper,
      Paper.white,
    );
  });
}
