part of 'score_audio.dart';

/// What's on the score: adding, naming, sharing and taking off.
extension ScoreAudioList on ScoreAudio {
  /// Lists the [ScoreAudio.awayTakes] whose files have come, and loads the
  /// audio whose files have.
  void filesArrived() {
    if (awayTakes.isEmpty && player.failed.isEmpty) return;
    awayTakes.removeWhere((path) => File(path).existsSync());
    if (!_released) {
      player.retry(
        (v) =>
            !PendingFiles.shared.contains(AudioLibrary.relative(v.path!)) &&
            File(v.path!).existsSync() &&
            _retried.add(v.path!),
      );
    }
    if (current == null && !_released) tickSomething();
    _notify();
  }

  void _libraryChanged() {
    library.rejoined.forEach((from, to) => _rekey('lib:$from', 'lib:$to'));
    final here = {for (final s in sources) s.key};
    final had = ticked.length;
    ticked.removeWhere((k) => k.startsWith('lib:') && !here.contains(k));
    ticked.length < had ? tickSomething() : refresh();
    _notify();
  }

  /// Adds a new recording at the end of the list. [start] is where it
  /// begins beside what it was made along with. It plays if nothing else is
  /// ticked.
  void addTake(Take take, Duration? start) {
    final key = ScoreAudio.takeKey(take);
    _toEnd([key]);
    takes.add(take);
    if (start != null) starts[key] = start;
    if (current == null) ticked.add(key);
    refresh();
    _notify();
  }

  /// Where recording [s] is among the [takes]: its length may have been
  /// found since [s] was listed.
  int _takeAt(AudioSource s) => s.take == null
      ? -1
      : takes.indexWhere((t) => ScoreAudio.takeKey(t) == s.key);

  /// Renames [s] (from the library, everywhere it's used).
  void rename(AudioSource s, String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    if (s.libraryId case final id?) return library.rename(id, n);
    final i = _takeAt(s);
    if (i < 0) return;
    final renamed = (name: n, length: takes[i].length, path: s.path);
    takes[i] = renamed;
    _rekey(s.key, ScoreAudio.takeKey(renamed));
    _mixed();
  }

  /// Takes [s] off this score: library audio stays in the library; a
  /// recording is deleted. Its file waits [undoFor] first, and the callback
  /// returned puts it back until then (null for library audio). With
  /// nothing left ticked, the first of the others is.
  VoidCallback? removeFromScore(
    AudioSource s, {
    Duration undoFor = Duration.zero,
  }) {
    if (!audioEditable) return null;
    final at = _takeAt(s);
    final take = at < 0 ? s.take : takes[at];
    final removed = take == null
        ? null
        : RemovedTake(
            take: take,
            key: s.key,
            at: at,
            cues: cuesFor(s.key),
            volume: volumes[s.key],
            start: starts[s.key],
            loops: [
              for (final l in loops)
                if (l.keys.contains(s.key)) l,
            ],
            order: [...order],
            played: ticked.contains(s.key),
          );
    final played = ticked.remove(s.key);
    if (s.libraryId case final id?) {
      library.detach(id, _score);
    } else if (at >= 0) {
      takes.removeAt(at);
    }
    cueMap.remove(s.key);
    final alone = played && current == null;
    if (alone) tickSomething();
    if (alone) removed?.instead = current?.key;
    _mixed();
    if (take == null || removed == null) return null;
    // Undone, or the file deleted: whichever comes first.
    var settled = false;
    void finish() {
      if (settled) return;
      settled = true;
      deleteFile?.call(take);
    }

    if (undoFor == Duration.zero) {
      finish();
      return null;
    }
    Timer(undoFor, finish);
    return () {
      if (settled) return;
      settled = true;
      if (_closed) return putBackClosed?.call(removed);
      putBack(removed);
    };
  }

  /// Puts a deleted recording back, as it was here.
  void putBack(RemovedTake r) {
    takes.insert(r.at.clamp(0, takes.length), r.take);
    if (r.cues.isNotEmpty) cueMap[r.key] = r.cues;
    if (r.volume case final v?) volumes[r.key] = v;
    if (r.start case final s?) starts[r.key] = s;
    loops.addAll([
      for (final l in r.loops)
        if (!loops.contains(l)) l,
    ]);
    final all = r.orderedIn([...order]);
    order
      ..clear()
      ..addAll(all);
    if (r.played) {
      ticked
        ..add(r.key)
        ..remove(r.instead);
    }
    if (current == null) ticked.add(r.key);
    _mixed();
  }

  /// Saves recording [s] to the library, so other scores can use it;
  /// returns its library id.
  String saveToLibrary(AudioSource s) {
    if (s.libraryId case final id?) return id;
    final at = _takeAt(s);
    final t = at < 0 ? s.take! : takes[at];
    // It keeps its place in the list, and goes on playing.
    _toEnd(const []);
    library.removeListener(_onLibrary);
    final a = library.adopt(
      name: t.name,
      file: t.path == null ? null : AudioLibrary.relative(t.path!),
      length: t.length,
      scores: {_score},
      fromTake: true,
    );
    library.addListener(_onLibrary);
    takes.remove(t);
    _rekey(s.key, 'lib:${a.id}');
    _mixed();
    return a.id;
  }

  /// Puts [s] on [others] as well as this score (saving a recording to the
  /// library first).
  void useWith(AudioSource s, Set<int> others) {
    final id = saveToLibrary(s);
    library.setScores(id, {...others, _score});
  }

  /// Adds library audio [ids] to the end of this score's list. The first
  /// plays if nothing else is ticked.
  void addFromLibrary(Iterable<String> ids) {
    final keys = [for (final id in ids) 'lib:$id'];
    _toEnd(keys);
    for (final id in ids) {
      library.attach(id, _score);
    }
    tickSomething(preferred: keys.firstOrNull);
    onSaved?.call();
  }

  /// Fixes the list's order as it is, with [keys] at its end.
  void _toEnd(List<String> keys) {
    final all = {...order, for (final s in sources) s.key}
      ..removeAll(keys)
      ..addAll(keys);
    order
      ..clear()
      ..addAll(all);
  }

  /// [from] is called [to] from now on.
  void _rekey(String from, String to) {
    if (from == to) return;
    if (cueMap.remove(from) case final c?) cueMap[to] = c;
    if (volumes.remove(from) case final v?) volumes[to] = v;
    if (starts.remove(from) case final s?) starts[to] = s;
    if (ticked.remove(from)) ticked.add(to);
    final i = order.indexOf(from);
    if (i >= 0) order[i] = to;
    for (final l in loops) {
      final k = l.keys.indexOf(from);
      if (k >= 0) l.keys[k] = to;
    }
    player.rekey(from, to);
  }
}
