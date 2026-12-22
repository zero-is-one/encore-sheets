part of 'ensemble_session.dart';

/// Whether a follower's score turns with the leader's pages.
enum PageMatch {
  /// The same PDF, or the player said to follow anyway.
  follows,

  /// Not known yet: the PDFs are still being compared.
  checking,

  /// Another version, such as the player's own part: its page 3 isn't the
  /// leader's, so the player turns.
  different,
}

/// Following: which score here is the one the leader is on, and whether
/// its pages are the same.
extension EnsembleMatch on Ensemble {
  /// The score to show for the one the leader is on: the leader's version
  /// where this device reads that, else this library's copy. Null when
  /// it's still coming, or there's none.
  Score? get leaderScore {
    final st = state;
    if (st == null) return null;
    return sharedScore(st.uid) ??
        (_expects(st.uid) ? null : Ensemble._scoreFor(st.uid, st.title));
  }

  /// Whether [s], open here, is the score the leader is on.
  bool isLeaderScore(Score s) {
    final st = state;
    if (st == null) return false;
    // A shared score is the one when it's this session's.
    if (SharedScores.has(s)) return sharedScore(st.uid)?.id == s.id;
    return sharedScore(st.uid) == null && !_expects(st.uid) && isLeaderPiece(s);
  }

  /// Whether [s] is the piece the leader is on, in this version or another.
  /// By its title only where no score here has the leader's uid: two scores
  /// can be called the same.
  bool isLeaderPiece(Score s) {
    final st = state;
    if (st == null) return false;
    if (st.uid.isNotEmpty && s.uid == st.uid) return true;
    return Ensemble._scoreWith(st.uid) == null &&
        sameScore(st.uid, st.title, s.uid, s.title);
  }

  /// Whether [s], the score the leader is on ([isLeaderScore]), has the
  /// leader's pages. While [PageMatch.checking], [onLeaderMoved] is called
  /// again once it's known.
  PageMatch matchOf(Score s) {
    final st = state;
    if (st == null || SharedScores.has(s)) return PageMatch.follows;
    // The remote control has no score of its own: its players' pages turn
    // together, whatever they read.
    if (leaderRemote) return PageMatch.follows;
    if (prefs.followsAnyway(s.uid, st.uid)) return PageMatch.follows;
    if (leaderVersion < 2) {
      // It doesn't say which PDF it has: only a synced or shared copy is
      // taken for the same.
      return s.uid.isNotEmpty && s.uid == st.uid
          ? PageMatch.follows
          : PageMatch.different;
    }
    if (_leaderPdf.isEmpty) return PageMatch.checking;
    final mine = _myKeys[(s.id, documentVersion(s))];
    if (mine == null) {
      unawaited(_readMine(s));
      return PageMatch.checking;
    }
    return mine == _leaderPdf ? PageMatch.follows : PageMatch.different;
  }

  Future<void> _readMine(Score s) async {
    final at = (s.id, documentVersion(s));
    if (!_reading.add(at)) return;
    // A PDF that can't be read matches none.
    _myKeys[at] = await PdfKey.of(s) ?? '!';
    _reading.remove(at);
    if (role != EnsembleRole.follow) return;
    if (state case final st?) onLeaderMoved?.call(st);
    _notify();
  }

  /// Follow pages anyway: from now on [s] turns with the leader's score,
  /// in later sessions too.
  void followAnyway(Score s) {
    final st = state;
    if (st == null) return;
    prefs.followAnyway(s.uid, st.uid);
    onLeaderMoved?.call(st);
    _notify();
  }
}
