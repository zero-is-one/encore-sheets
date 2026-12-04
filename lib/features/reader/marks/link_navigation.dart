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

/// "Jump or turn": the first link starting on a page showing ([visible],
/// 0-based), from the run's next link on, then from the top. Moves the run
/// past it. Turns when none starts on screen.
LinkStep jumpOrTurn(List<JumpLink> links, LinkRun run, Set<int> visible) {
  if (run.ignore || links.isEmpty) return _turn;
  final start = run.next.clamp(0, links.length);
  for (final i in [
    for (var i = start; i < links.length; i++) i,
    for (var i = 0; i < start; i++) i,
  ]) {
    if (visible.contains(links[i].from)) {
      run.next = i + 1;
      return (link: links[i], back: false, edge: run.next >= links.length);
    }
  }
  return _turn;
}

/// "Next link, or turn": follows the run's next link if it starts on a
/// page showing, and moves on to the one after; else turns.
LinkStep nextLink(List<JumpLink> links, LinkRun run, Set<int> visible) {
  if (run.ignore || run.next >= links.length) return _turn;
  final l = links[run.next];
  if (!visible.contains(l.from)) return _turn;
  run.next++;
  return (link: l, back: false, edge: run.next >= links.length);
}

/// "Previous link, or go back": from the last link taken's landing back
/// to its start, if that landing is showing; else turns back.
LinkStep previousLink(List<JumpLink> links, LinkRun run, Set<int> visible) {
  if (run.ignore || run.next <= 0 || run.next > links.length) return _turn;
  final l = links[run.next - 1];
  if (!visible.contains(l.to)) return _turn;
  run.next--;
  return (link: l, back: true, edge: run.next == 0);
}
