import 'score_marks.dart';

/// Where a performance is in a score's links, for the pedal and key
/// actions that follow them in list order. It starts over when the score
/// changes. With [ignore] on, those actions just turn pages.
class LinkRun {
  /// Index of the link "next link" takes ([JumpLink] list order).
  int next = 0;
  bool ignore = false;

  void reset() {
    next = 0;
    ignore = false;
  }
}

/// What a link action decided: follow [link] (from its start to its
/// landing, or back from its landing to its start with [back]), or turn
/// the page when [link] is null. [edge] says the run just reached its last
/// link (going on) or its first (going back).
typedef LinkStep = ({JumpLink? link, bool back, bool edge});

const LinkStep _turn = (link: null, back: false, edge: false);

/// Whether [l] stays in the score. A piece keeps links from or to pages of
/// its book it no longer shows, which no run takes: [pages] is how many it
/// shows (null: all there are).
bool _inside(JumpLink l, int? pages) =>
    pages == null || l.from < pages && l.to < pages;

/// "Jump or turn": the first link starting on a page showing ([visible],
/// 0-based), from the run's next link on, then from the top. Moves the run
/// past it. Turns when none starts on screen.
LinkStep jumpOrTurn(
  List<JumpLink> links,
  LinkRun run,
  Set<int> visible, {
  int? pages,
}) {
  if (run.ignore || links.isEmpty) return _turn;
  final start = run.next.clamp(0, links.length);
  for (final i in [
    for (var i = start; i < links.length; i++) i,
    for (var i = 0; i < start; i++) i,
  ]) {
    if (visible.contains(links[i].from) && _inside(links[i], pages)) {
      run.next = i + 1;
      return (link: links[i], back: false, edge: _isLast(links, run, pages));
    }
  }
  return _turn;
}

/// No link is left after those the run has taken.
bool _isLast(List<JumpLink> links, LinkRun run, int? pages) =>
    !links.skip(run.next).any((l) => _inside(l, pages));

/// "Next link, or turn": follows the run's next link if it starts on a
/// page showing, and moves on to the one after; else turns.
LinkStep nextLink(
  List<JumpLink> links,
  LinkRun run,
  Set<int> visible, {
  int? pages,
}) {
  if (run.ignore || _isLast(links, run, pages)) return _turn;
  while (!_inside(links[run.next], pages)) {
    run.next++;
  }
  final l = links[run.next];
  if (!visible.contains(l.from)) return _turn;
  run.next++;
  return (link: l, back: false, edge: _isLast(links, run, pages));
}

/// "Previous link, or go back": from the last link taken's landing back
/// to its start, if that landing is showing; else turns back.
LinkStep previousLink(
  List<JumpLink> links,
  LinkRun run,
  Set<int> visible, {
  int? pages,
}) {
  if (run.ignore || run.next > links.length) return _turn;
  bool taken() => links.take(run.next).any((l) => _inside(l, pages));
  if (!taken()) return _turn;
  var at = run.next - 1;
  while (!_inside(links[at], pages)) {
    at--;
  }
  final l = links[at];
  if (!visible.contains(l.to)) return _turn;
  run.next = at;
  return (link: l, back: true, edge: !taken());
}
