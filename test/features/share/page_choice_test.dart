import 'package:encore_sheets/features/share/page_choice.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('starts on all pages, with From–to on the open ones', () {
    final c = PageChoice(214, open: (from: 11, to: 12));
    expect((c.mode, c.pages, c.length), (PagesMode.all, null, 214));
    expect((c.from, c.to), (12, 13));
    final open = c.withMode(PagesMode.open);
    expect((open.pages, open.length), ((from: 11, to: 12), 2));
    // No page open: from the first.
    expect((PageChoice(9).from, PageChoice(9).to), (1, 1));
  });

  test('From and To stay in order and inside the score', () {
    final c = PageChoice(
      20,
      open: (from: 4, to: 4),
    ).withMode(PagesMode.range).withTo(8);
    expect(c.pages, (from: 4, to: 7));
    expect(c.withFrom(12).pages, (from: 11, to: 11));
    expect(c.withTo(2).pages, (from: 1, to: 1));
    expect(c.withFrom(0).from, 1);
    expect(c.withTo(999).to, 20);
    // Every page is the whole score.
    expect(c.withFrom(1).withTo(20).pages, isNull);
  });

  test('follows the open page', () {
    final c = PageChoice(5, open: (from: 0, to: 0)).withMode(PagesMode.open);
    expect(c.withOpen((from: 3, to: 9)).pages, (from: 3, to: 4));
    expect(c.withOpen(null).mode, PagesMode.all);
  });
}
