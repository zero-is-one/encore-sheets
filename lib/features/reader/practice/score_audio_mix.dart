part of 'score_audio.dart';

/// What plays, how loud and in which order, and the loops kept.
extension ScoreAudioMix on ScoreAudio {
  /// What's ticked, in the list's order.
  List<AudioSource> get playing => [
    for (final s in sources)
      if (ticked.contains(s.key)) s,
  ];

  /// The first of what's [playing], or null when nothing is ticked.
  AudioSource? get current => playing.firstOrNull;

  /// Hands the player what's ticked.
  void refresh() {
    if (_released || _closed) return;
    player.setVoices([
      for (final s in playing)
        if (!_writing.contains(s.take))
          AudioVoice(
            key: s.key,
            name: s.name,
            path: s.path,
            length: s.length,
            start: starts[s.key] ?? Duration.zero,
            volume: volumeOf(s.key),
            cues: cueMap[s.key] ??= [],
          ),
    ], inOrder: _inOrder);
  }

  void _mixed() {
    refresh();
    onSaved?.call();
    _notify();
  }

  /// Ticks [preferred], or the first, when nothing on the score is ticked.
  /// That stands ready: what played, if anything did, is gone.
  void tickSomething({String? preferred}) {
    final all = sources;
    if (all.isNotEmpty && !all.any((s) => ticked.contains(s.key))) {
      if (!_released) player.pause();
      ticked.add(
        all.any((s) => s.key == preferred) ? preferred! : all.first.key,
      );
    }
    refresh();
    _notify();
  }

  void toggleTick(AudioSource s) {
    if (!ticked.remove(s.key)) ticked.add(s.key);
    _mixed();
  }

  /// Ticks [s] and nothing else.
  void playOnly(AudioSource s) {
    ticked
      ..clear()
      ..add(s.key);
    _mixed();
  }

  void setInOrder(bool on) {
    if (on == _inOrder) return;
    _inOrder = on;
    _mixed();
  }

  /// Puts row [from] of the list where row [to] is.
  void moveSource(int from, int to) {
    final keys = [for (final s in sources) s.key];
    keys.insert(to, keys.removeAt(from));
    order
      ..removeWhere(keys.contains)
      ..insertAll(0, keys);
    _mixed();
  }

  double volumeOf(String key) => volumes[key] ?? 1;

  void setVolume(String key, double to) {
    final v = to.clamp(0.0, 1.0);
    v == 1 ? volumes.remove(key) : volumes[key] = v;
    player.setVoiceVolume(key, v);
    onSaved?.call();
    _notify();
  }

  /// The learnt page turns for [key].
  List<PageCue> cuesFor(String key) => [...?cueMap[key]];

  /// Replaces every source's learnt page turns.
  void setCues(Map<String, List<PageCue>> cues) {
    cueMap
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value) in cues.entries) key: [...value],
      });
    refresh();
    _notify();
  }

  void _lengthKnown(AudioVoice v) {
    if (v.key.startsWith('lib:')) {
      return library.setLength(v.key.substring(4), v.length);
    }
    final i = takes.indexWhere((t) => ScoreAudio.takeKey(t) == v.key);
    if (i < 0 || takes[i].length == v.length) return;
    final t = takes[i];
    takes[i] = (name: t.name, length: v.length, path: t.path);
    // Those kept that go on in the next end later or sooner by as much, and
    // none goes on past the end of its own audio.
    for (final l in loops) {
      if (!l.keys.contains(v.key)) continue;
      if (l.inOrder && l.keys.last != v.key) l.b += v.length - t.length;
      if (_endFor(l) case final end? when l.b > end && l.a < end) l.b = end;
    }
    // Not saved by itself: a sync may be writing. It's saved with the loop,
    // which just moved along with it, and found again until then.
  }

  /// Where the audio of [l] is over, in the time [l] is kept in: that of its
  /// first. Null while not all the lengths are known.
  Duration? _endFor(SavedLoop l) {
    final lengths = {
      for (final a in library.onScore(_score)) 'lib:${a.id}': a.length,
      for (final t in takes) ScoreAudio.takeKey(t): t.length,
    };
    Duration startOf(String key) => starts[key] ?? Duration.zero;
    var end = Duration.zero;
    for (final key in l.keys) {
      final length = lengths[key] ?? Duration.zero;
      if (length == Duration.zero) return null;
      final to = l.inOrder
          ? end + length
          : startOf(key) - startOf(l.keys.first) + length;
      if (to > end) end = to;
    }
    return end;
  }

  // Loops.

  /// Where [l] is on the player's time line, or null when what's ticked
  /// doesn't have it, or not all of it.
  (Duration, Duration)? placeOf(SavedLoop l) {
    final steps = player.steps;
    // Kept while all of it played together: now it's in any one of them that
    // sounds from its start to its end.
    if (!l.inOrder && l.keys.length > 1 && player.inOrder) {
      final here = {for (final s in steps) s.voices.first.key};
      if (!here.containsAll(l.keys)) return null;
      final from = l.a + (starts[l.keys.first] ?? Duration.zero);
      for (final key in l.keys) {
        final a = from - (starts[key] ?? Duration.zero);
        final b = a + (l.b - l.a);
        for (final s in steps) {
          final v = s.voices.first;
          if (v.key != key || a < Duration.zero || b > v.length) continue;
          return (s.timeOf(v, a), s.timeOf(v, b));
        }
      }
      return null;
    }
    final i = steps.indexWhere(
      (s) => s.voices.any((v) => v.key == l.keys.first),
    );
    if (i < 0) return null;
    if (l.inOrder && l.keys.length > 1) {
      final row = steps.skip(i).take(l.keys.length);
      final keys = [for (final s in row) s.voices.first.key];
      if (!player.inOrder || keys.join('\n') != l.keys.join('\n')) return null;
    } else if (!steps[i].voices.map((v) => v.key).toSet().containsAll(l.keys)) {
      return null;
    }
    final v = steps[i].voices.firstWhere((v) => v.key == l.keys.first);
    final a = steps[i].timeOf(v, l.a);
    final b = a + (l.b - l.a);
    return a < Duration.zero ? null : (a, b);
  }

  /// The loops whose audio is all on the score.
  List<SavedLoop> get loopsHere {
    final keys = {for (final s in sources) s.key};
    return [
      for (final l in loops)
        if (keys.containsAll(l.keys)) l,
    ];
  }

  bool _isSet(SavedLoop l) => switch (placeOf(l)) {
    (final a, final b) => a == player.loopA && b == player.loopB,
    null => false,
  };

  /// [l] is the loop playing round.
  bool isLooping(SavedLoop l) => player.looping && _isSet(l);

  /// The loop set is one of those kept.
  bool get loopIsKept => loopsHere.any(_isSet);

  /// Keeps the loop that's set as [name].
  void keepLoop(String name) {
    if (!player.hasLoopPoints || !player.linked) return;
    final (a, b) = (player.loopA!, player.loopB!);
    final within = [
      for (final s in player.steps)
        if (s.end > a && s.at < b) s,
    ];
    if (within.isEmpty) return;
    final first = within.first.voices.first;
    final from = within.first.within(first, a);
    loops.add(
      SavedLoop(
        name: name,
        keys: [
          for (final s in within)
            for (final v in s.voices) v.key,
        ],
        inOrder: player.inOrder,
        a: from,
        b: from + (b - a),
      ),
    );
    onSaved?.call();
    _notify();
  }

  /// Loops [l] from its start, ticking its audio if it isn't, and putting
  /// it in the loop's order in the list if it's played in order. The one
  /// playing round is switched off.
  void useLoop(SavedLoop l) {
    if (isLooping(l)) return player.setLoopOn(false);
    var place = placeOf(l);
    // Several play as they were when it was kept: together, or in turn.
    if (place == null || l.keys.length > 1 && _inOrder != l.inOrder) {
      ticked
        ..clear()
        ..addAll(l.keys);
      if (l.keys.length > 1) {
        _inOrder = l.inOrder;
        if (l.inOrder) _listInOrder(l.keys);
      }
      refresh();
      place = placeOf(l);
      onSaved?.call();
    }
    if (place case (final a, final b)) {
      player
        ..makeLoop(a, b)
        ..seek(a)
        ..play();
    }
    _notify();
  }

  /// Puts [keys] in this order in the list, in the places they have there.
  void _listInOrder(List<String> keys) {
    final next = keys.iterator;
    final all = [
      for (final s in sources)
        keys.contains(s.key) && next.moveNext() ? next.current : s.key,
    ];
    order
      ..removeWhere(all.contains)
      ..insertAll(0, all);
  }

  void renameLoop(SavedLoop l, String name) {
    if (name.trim().isEmpty) return;
    l.name = name.trim();
    onSaved?.call();
    _notify();
  }

  void removeLoop(SavedLoop l) {
    loops.remove(l);
    onSaved?.call();
    _notify();
  }
}
