import 'package:encore_sheets/features/reader/marks/link_navigation.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';

JumpLink _link(int from, int to) =>
    JumpLink(label: '$from→$to', from: from, at: Offset.zero, to: to);

void main() {
  // A D.S. on page 3 back to page 1, then a To Coda on page 2 on to page 5.
  final ds = _link(3, 1);
  final coda = _link(2, 5);
  final links = [ds, coda];

  test('next link follows the list in order, then turns', () {
    final run = LinkRun();
    expect(nextLink(links, run, {1}).link, isNull, reason: 'D.S. not here');
    final first = nextLink(links, run, {3});
    expect(first.link, ds);
    expect(first.edge, isFalse);
    expect(nextLink(links, run, {3}).link, isNull, reason: 'coda is next');
    final second = nextLink(links, run, {2});
    expect(second.link, coda);
    expect(second.edge, isTrue, reason: 'that was the last link');
    expect(nextLink(links, run, {2}).link, isNull);
  });

  test('previous link goes back from a landing to its start', () {
    final run = LinkRun()..next = 2;
    expect(previousLink(links, run, {1}).link, isNull, reason: 'not at p.5');
    final back = previousLink(links, run, {5});
    expect(back.link, coda);
    expect(back.back, isTrue);
    expect(run.next, 1);
    final first = previousLink(links, run, {1});
    expect(first.link, ds);
    expect(first.edge, isTrue, reason: 'back at the first link');
    expect(previousLink(links, run, {1}).link, isNull);
  });

  test('jump or turn takes a link starting on screen, from the next on', () {
    final run = LinkRun();
    expect(jumpOrTurn(links, run, {4}).link, isNull);
    expect(jumpOrTurn(links, run, {2, 3}).link, ds);
    expect(run.next, 1);
    expect(jumpOrTurn(links, run, {2, 3}).link, coda);
    // Past the end it starts again from the top.
    expect(jumpOrTurn(links, run, {3}).link, ds);
  });

  test("links out of a shortened piece's pages are passed over", () {
    // The piece shows pages 1 to 4 (0-based 0 to 3) now.
    final out = _link(4, 0);
    final into = _link(2, 6);
    final last = _link(3, 0);
    final all = [out, ds, into, last, out];
    const pages = 4;
    final run = LinkRun();
    expect(nextLink(all, run, {3}, pages: pages).link, ds);
    expect(nextLink(all, run, {2}, pages: pages).link, isNull);
    final end = nextLink(all, run, {3}, pages: pages);
    expect((end.link, end.edge), (last, true));
    expect(nextLink(all, run, {3}, pages: pages).link, isNull);

    expect(previousLink(all, run, {0}, pages: pages).link, last);
    final first = previousLink(all, run, {1}, pages: pages);
    expect((first.link, first.edge), (ds, true));
    expect(previousLink(all, run, {0}, pages: pages).link, isNull);

    expect(jumpOrTurn(all, LinkRun(), {2}, pages: pages).link, isNull);
    // With the whole of it showing, they're taken again.
    expect(nextLink(all, LinkRun(), {4}).link, out);
  });

  test('ignoring links only turns, until reset', () {
    final run = LinkRun()..ignore = true;
    expect(nextLink(links, run, {3}).link, isNull);
    expect(jumpOrTurn(links, run, {3}).link, isNull);
    run.reset();
    expect(nextLink(links, run, {3}).link, ds);
  });
}
