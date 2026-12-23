part of 'library.dart';

/// See [Library.adopt].
void _adopt(Library to, Library fresh) {
  final was = {
    for (final s in [...to._scores, for (final t in to._trash) t.score])
      s.id: s,
  };
  to._scores = fresh._scores;
  to._setlists = fresh._setlists;
  to._libraries = fresh._libraries;
  to._current = fresh._current;
  to._trash
    ..clear()
    ..addAll(fresh._trash);
  to._setlistTrash
    ..clear()
    ..addAll(fresh._setlistTrash);
  for (final (mine, theirs) in [
    (to._goneScores, fresh._goneScores),
    (to._goneSetlists, fresh._goneSetlists),
    (to._goneLibraries, fresh._goneLibraries),
    (to._recoveredSetlists, fresh._recoveredSetlists),
  ]) {
    mine
      ..clear()
      ..addAll(theirs);
  }
  to._recents
    ..clear()
    ..addAll(fresh._recents);
  to.activeSetlistId = fresh.activeSetlistId;
  to.activePosition = fresh.activePosition;
  to.lastSetlistId = fresh.lastSetlistId;
  to.lastPosition = fresh.lastPosition;
  to._revision++;
  Library.invalidateFiles();
  for (final s in to._scores) {
    final old = was[s.id];
    if (old != null &&
        (old.file != s.file ||
            old.edited[ScoreSection.document] !=
                s.edited[ScoreSection.document])) {
      Library.bumpRevision(s.id);
    }
  }
}
