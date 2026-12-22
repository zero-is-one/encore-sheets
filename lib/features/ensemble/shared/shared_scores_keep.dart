part of 'shared_scores.dart';

/// Keep scores: moving a session's scores into the library.
extension KeepShared on SharedScores {
  /// Puts session [s]'s scores in the library with the markings they have
  /// now, the leader's and the player's. One the library has already (the
  /// same uid, or the same PDF) isn't added again and that copy is left as
  /// it is; the player's markings on the shared one are then kept for when
  /// it's shared again.
  ///
  /// Returns the library's id for each shared score's. If it fails
  /// part-way (the storage is full), those done are kept and the others
  /// still wait for an answer.
  Future<Map<int, int>> keepAll(SharedSession s) async {
    final to = <int, int>{};
    try {
      // An older version of a score, open when the leader's changes came,
      // isn't kept beside the newer one: its reader goes on to that.
      final all = [...s.entries];
      final old = {
        for (final e in all)
          if (s.replaced(e)) e,
      };
      final left = [
        for (final e in all)
          if (!old.contains(e)) e,
      ];
      // One being read goes last: its reader moves on to the library's copy
      // only at the end, and what's drawn until then goes along.
      bool read(SharedEntry e) =>
          s.entries.any((o) => o.uid == e.uid && _open.containsKey(o.id));
      while (left.isNotEmpty) {
        final e = left.firstWhere((e) => !read(e), orElse: () => left.first);
        left.remove(e);
        final had = await _inLibrary(e);
        if (had != null) {
          _stashOwn(e);
          to[e.id] = had.id;
        } else {
          to[e.id] = await _moveIn(e);
        }
        // A reader still showing it goes on to the library's.
        e
          ..keptAs = to[e.id]
          ..leaving = true;
        for (final o in old.where((o) => o.uid == e.uid)) {
          to[o.id] = to[e.id]!;
          if (!o.passedOn) _stashOwn(o);
          o
            ..keptAs = to[e.id]
            ..leaving = true;
          if (!_open.containsKey(o.id)) _drop(s, o);
        }
        if (!_open.containsKey(e.id)) _drop(s, e);
      }
      s.answered = true;
    } finally {
      _tidy(s);
    }
    return to;
  }

  /// The library's own copy of [e]: the same score, or another with the
  /// same PDF (and pages).
  Future<Score?> _inLibrary(SharedEntry e) async {
    final library = Library.shared;
    final same = library.scores.where((s) => s.uid == e.uid).firstOrNull;
    if (same != null) return same;
    final size = SharedScores.pdfFile(e.hash).lengthSync();
    final range = e.key.contains(':') ? e.key.split(':').last : null;
    for (final s in library.scores) {
      // Reading every PDF would take long: first by what's cheap to ask.
      if (range != null) {
        if (!s.isItem || '${s.from}-${s.to}' != range) continue;
      } else {
        if (s.isItem) continue;
        final path = Library.pathOf(s);
        if (path == null || File(path).lengthSync() != size) continue;
      }
      if (await PdfKey.of(s) == e.key) return s;
    }
    return null;
  }

  Future<int> _moveIn(SharedEntry e) async {
    final library = Library.shared;
    final id = library.reserveScoreId();
    final file = 'scores/$id.pdf';
    final to = AppStorage.file(file);
    await to.parent.create(recursive: true);
    try {
      await SharedScores.pdfFile(e.hash).copy(to.path);
    } on Object {
      SharedScores._delete(to);
      rethrow;
    }
    final ink = _plain(ScoreInk.of(e.id).toJson());
    AppStorage.write('ink/$id', ink);
    AppStorage.write('marks/$id', _plain(marksToJson(ScoreMarks.of(e.id))));
    // The id may have been an erased score's, whose markings are loaded.
    ScoreInk.forget(id);
    ScoreMarks.forget(id);
    final s = e.score;
    library.add(
      Score(
        id: id,
        title: s.title,
        composer: s.composer,
        era: s.era,
        pages: s.pages,
        tags: s.tags,
        rating: s.rating,
        difficulty: s.difficulty,
        keySignature: s.keySignature,
        seconds: s.seconds,
        addedAt: DateTime.now(),
        annotated: ink.keys.any((k) => int.tryParse(k) != null),
        file: file,
        // The leader's, so it's known as the same score next time. Not
        // when the player threw that one away: it stays in the Trash.
        uid: library.scoreByUid(s.uid) == null ? s.uid : newUid(),
      ),
    );
    return id;
  }
}
