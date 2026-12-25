part of 'audio_track.dart';

/// A place in the audio, whichever way it's laid out: how far into each of
/// the audio playing there.
typedef _Spot = List<(AudioVoice, Duration)>;

/// The time line: which audio sounds when, all of it kept in step with the
/// play head.
extension AudioTrackVoices on AudioTrack {
  /// Another further out of step than this is brought back at once; one
  /// closer than [_near] is left alone.
  static const _far = Duration(milliseconds: 400);
  static const _near = Duration(milliseconds: 50);

  /// Plays [voices] (by key: one there already goes on as it was), one
  /// after another when [inOrder]. The play head and the loop stay at the
  /// same place in the audio.
  void setVoices(List<AudioVoice> voices, {bool inOrder = false}) {
    final old = {for (final v in _voices) v.key: v};
    final next = [for (final v in voices) _kept(old[v.key], v) ?? _opened(v)];
    final gone = _voices.where((v) => !next.contains(v)).toList();
    final here = _steps.isEmpty ? null : _spotAt(position);
    final stays = here?.any((s) => next.contains(s.$1)) ?? false;
    _relay(() {
      _voices = next;
      _inOrder = inOrder;
    });
    for (final v in gone) {
      v.dispose();
    }
    _retune();
    if (!linked) {
      pause();
    } else if (stays) {
      _reconcile();
    } else {
      // The loop went with its audio, and so does its rest.
      _restLeft = Duration.zero;
      _startFromHere();
    }
    _notify();
  }

  /// [old], brought up to date with [to], if it's the same file.
  AudioVoice? _kept(AudioVoice? old, AudioVoice to) {
    String? plain(String? path) => path?.replaceAll(r'\', '/');
    if (old == null || plain(old.path) != plain(to.path)) return null;
    old
      ..name = to.name
      ..start = to.start
      ..cues = to.cues
      ..setVolume(to.volume);
    if (old.length == Duration.zero) old.length = to.length;
    return old;
  }

  /// How loud [key] plays, if it's here.
  void setVoiceVolume(String key, double to) {
    for (final v in _voices) {
      if (v.key == key) v.setVolume(to);
    }
  }

  /// [from] is called [to] from now on.
  void rekey(String from, String to) {
    for (final v in _voices) {
      if (v.key == from) v.key = to;
    }
  }

  /// Where the sound is right now, as [AudioVoice.start] counts it: where a
  /// recording beginning now would begin. Null while nothing sounds.
  Duration? get placeInMix {
    if (!playing || _starting || !linked || _restLeft > Duration.zero) {
      return null;
    }
    final step = now;
    final v = _leading;
    if (v == null) {
      if (step.voices.any((v) => v.sounds)) return null;
      return step.within(step.voices.first, position) + step.voices.first.start;
    }
    // What's heard is a little behind where the players are.
    return v.position + v.start - EngineFilePlayer.delay * heardSpeed;
  }

  AudioVoice _opened(AudioVoice v) {
    v
      ..open(onState: () => _stateChanged(v), make: testPlayer)
      ..tune(heardSpeed, AudioTrack.pitchFactor(pitch, cents));
    unawaited(_load(v));
    return v;
  }

  Future<bool> _load(AudioVoice v) => v
      .load((length) {
        if (_disposed || !_voices.contains(v) || length == v.length) return;
        _relay(() => v.length = length);
        onLength?.call(v);
        _notify();
      })
      .then((loaded) {
        if (!loaded && !_disposed && _voices.contains(v)) _notify();
        return loaded;
      });

  /// Loads those of the [failed] that are [here] by now. If it's playing,
  /// they come in.
  void retry(bool Function(AudioVoice v) here) {
    for (final v in failed.where(here)) {
      v.forgetFailure();
      unawaited(
        _load(v).then((loaded) {
          if (!loaded || _disposed || !_voices.contains(v)) return;
          _reconcile();
          _notify();
        }),
      );
    }
  }

  /// Lays the steps out anew after [change], keeping the play head and the
  /// loop where they are in the audio. A loop whose audio went, or no
  /// longer follows on as it did, goes too.
  void _relay(VoidCallback change) {
    final had = _steps.isNotEmpty;
    final (a, b) = (loopA, loopB);
    final here = had ? _spotAt(position) : null;
    final from = had && a != null ? _spotAt(a) : null;
    final to = had && b != null ? _spotAt(b, ending: true) : null;
    final (voices, inOrder) = (_voices, _inOrder);
    final ends = to == null ? 0 : _steps.indexOf(_stepAt(b!, ending: true));
    change();
    _steps = [];
    if (_inOrder) {
      var at = Duration.zero;
      for (final v in _voices) {
        final s = AudioStep(at, [v]);
        _steps.add(s);
        at = s.end;
      }
    } else if (_voices.isNotEmpty) {
      _steps.add(AudioStep(Duration.zero, _voices));
    }
    // Followed in audio that has all of the loop, if any does: the others
    // are over before its end, or begin after its start.
    final loops = {
      for (final (v, local) in from ?? const <(AudioVoice, Duration)>[])
        if (_within(v, local)) v,
    };
    final all = to
        ?.where(
          (s) => loops.contains(s.$1) && _within(s.$1, s.$2, ending: true),
        )
        .map((s) => s.$1)
        .where((v) => _voices.contains(v))
        .firstOrNull;
    if (here != null) {
      position = _clamp(_timeOf(here, best: all) ?? Duration.zero);
    }
    if (a == null || b == null || from == null || to == null) return;
    final newA = _timeOf(from, best: all);
    var newB = _timeOf(to, best: all, ending: true);
    // The same audio, but longer or shorter than it said: what the loop has
    // is the same too, up to the end of what it ends in.
    final same = inOrder == _inOrder && listEquals(voices, _voices);
    if (same && newB != null) {
      final step = _steps[ends];
      if (step.length > Duration.zero && newB > step.end) newB = step.end;
    }
    final fits =
        newA != null &&
        newB != null &&
        (same ? newB > newA : newB - newA == b - a) &&
        newA >= Duration.zero &&
        (newB <= length || length == Duration.zero);
    loopA = fits ? newA : null;
    loopB = fits ? newB : null;
  }

  /// The step [t] is in. One that starts there, unless [ending].
  AudioStep _stepAt(Duration t, {bool ending = false}) => _steps.firstWhere(
    (s) => ending ? t <= s.end : t < s.end || (t == s.at && s.unmeasured),
    orElse: () => _steps.last,
  );

  _Spot _spotAt(Duration t, {bool ending = false}) {
    final step = _stepAt(t, ending: ending);
    return [for (final v in step.voices) (v, step.within(v, t))];
  }

  /// Whether [v] sounds at [local] in its own time.
  static bool _within(AudioVoice v, Duration local, {bool ending = false}) =>
      ending
      ? local > Duration.zero && local <= v.length
      : local >= Duration.zero && local < v.length;

  /// Where [spot] is on the time line now, by audio that sounds there: by
  /// [best] if that does. Only with none by any that's still here.
  Duration? _timeOf(_Spot spot, {AudioVoice? best, bool ending = false}) {
    Duration? found;
    var rank = 0;
    for (final (v, local) in spot) {
      final step = _steps.where((s) => s.voices.contains(v)).firstOrNull;
      if (step == null) continue;
      final r = !_within(v, local, ending: ending)
          ? 1
          : v == best
          ? 3
          : 2;
      if (r > rank) (found, rank) = (step.timeOf(v, local), r);
    }
    return found;
  }

  /// The next step after [step] with something to play.
  AudioStep? _after(AudioStep step) =>
      _steps.skip(_steps.indexOf(step) + 1).where((s) => !s.failed).firstOrNull;

  /// Stops the clock; the players are left to the caller.
  void _halt() {
    // Still starting, they aren't at the play head yet.
    if (_leading case final v? when !_starting) {
      position = _clamp(now.timeOf(v, v.position));
    }
    playing = false;
    _turn++;
    _starting = false;
    _restLeft = Duration.zero;
    _timer?.cancel();
    _aim?.cancel();
  }

  /// Has everything that sounds at the play head start there together. With
  /// [onward], one sounding already jumps without a break.
  void _startFromHere({bool onward = false}) =>
      unawaited(_start(onward: onward));

  Future<void> _start({required bool onward}) async {
    final turn = ++_turn;
    _aim?.cancel();
    _starting = false;
    if (!playing || !linked) return;
    if (!_voices.any((v) => v.sounds)) return;
    _starting = true;
    for (final v in _voices) {
      unawaited(_load(v));
    }
    if (!_mayPlay) {
      final may = await (testMayPlay?.call() ?? askToPlay());
      if (turn != _turn) return;
      // As in a call.
      if (!may) return pause();
      _mayPlay = true;
    }
    // They start together if they can, but one that takes long holds up only
    // what can't start without it, and joins later.
    await Future.wait([
      for (final v in now.voices)
        if (v.loading) v.soon,
    ]);
    if (turn != _turn) return;
    while (!now.voices.any((v) => v.ready && now.covers(v, position))) {
      final due = [
        for (final v in now.voices)
          if (v.loading) _load(v),
      ];
      if (due.isEmpty) break;
      await Future.any(due);
      if (turn != _turn) return;
    }
    if (now.failed) {
      _starting = false;
      return _goOn(now);
    }
    final step = now;
    final on = [
      for (final v in step.voices)
        if (v.ready && step.covers(v, position)) v,
    ];
    for (final v in _voices) {
      if (!on.contains(v)) v.hush();
    }
    if (onward && on.length == 1 && on.single.leads) {
      on.single.jump(step.within(on.single, position));
    } else {
      for (final v in on) {
        v.cue(step.within(v, position));
      }
      for (final v in on) {
        v
          ..joining = false
          ..play();
      }
    }
    if (turn == _turn) _starting = false;
  }

  /// The audio that says where the music is: of those sounding, the one
  /// that goes on the longest.
  AudioVoice? get _leading {
    if (_steps.isEmpty) return null;
    final step = now;
    AudioVoice? best;
    var end = Duration.zero;
    for (final v in step.voices) {
      if (!v.leads) continue;
      final to = step.timeOf(v, v.length);
      if (best == null || to > end) (best, end) = (v, to);
    }
    return best;
  }

  /// The clock: takes the play head to where the audio is, and starts and
  /// stops what's due. [aimed]: the next thing is due right now.
  void _beat({bool aimed = false}) {
    if (!playing || _starting) return;
    if (_restLeft > Duration.zero) {
      _restLeft -= tick;
      if (_restLeft <= Duration.zero) {
        _restLeft = Duration.zero;
        _startFromHere();
      }
      return _notify();
    }
    final step = now;
    if (_isOver(step)) return _goOn(step);
    if (_leading case final v?) {
      var to = step.timeOf(v, v.position);
      final due = _nextDue;
      if (aimed && due != null && to < due) {
        if (due - to < const Duration(milliseconds: 40)) to = due;
      }
      if (++_ticks % 20 == 0) _keepInStep(step, v);
      _move(to);
    } else if (step.unmeasured || step.voices.any((v) => v.joining)) {
      return;
    } else {
      // One whose file is over, short of the length it said it had.
      final over = [
        for (final v in step.voices)
          if (v.wanted && v.completed) step.timeOf(v, v.length),
      ]..sort();
      final end = over.lastOrNull;
      _move(end != null && end > position ? end : position + tick * heardSpeed);
    }
    _takeAim();
  }

  /// The next moment to hit exactly: the loop's end, or audio beginning.
  Duration? get _nextDue {
    Duration? next;
    void see(Duration t) {
      if (t > position && (next == null || t < next!)) next = t;
    }

    if (looping) see(loopB!);
    final step = now;
    for (final v in step.voices) {
      if (v.sounds && !v.wanted) see(step.timeOf(v, Duration.zero));
    }
    return next;
  }

  void _takeAim() {
    _aim?.cancel();
    if (!playing || _starting || _restLeft > Duration.zero) return;
    final due = _nextDue;
    if (due == null) return;
    final left = (due - position) * (1 / heardSpeed);
    if (left < tick) _aim = Timer(left, () => _beat(aimed: true));
  }

  /// The play head goes on to [to], round the loop, into the next audio or
  /// stopping at the end.
  void _move(Duration to) {
    if (!linked) return;
    final from = position;
    if (looping && from < loopB! && to >= loopB!) return _round(to - loopB!);
    final step = now;
    if (to < step.end) {
      _followCues(step, from, to);
      position = to;
    } else {
      _followCues(step, from, step.end);
      if (!_mayBeLonger(step)) return _goOn(step);
      // It waits here: the next beat after the loading goes on, or stops.
      position = step.end;
    }
    _reconcile();
    _notify();
  }

  /// The loop goes round, [over] past its end.
  void _round(Duration over) {
    _setTimes(_times + 1);
    _backToA();
    if (rest > Duration.zero && playing) {
      _restLeft = rest;
      _system ??= _pauses.listen(_systemPauses);
      _turn++;
      _aim?.cancel();
      for (final v in _voices) {
        v.hush();
      }
    } else {
      final silent = !now.voices.any((v) => v.sounds);
      if (silent && over < loopB! - loopA!) position += over;
      _startFromHere(onward: true);
    }
    _notify();
  }

  /// Starts what should sound at the play head and doesn't, and stops what
  /// does and shouldn't. The rest plays on.
  void _reconcile() {
    if (!playing || _starting || _restLeft > Duration.zero || !linked) return;
    final step = now;
    for (final v in _voices) {
      final on =
          v.sounds && step.voices.contains(v) && step.covers(v, position);
      if (on && !v.wanted) {
        unawaited(_join(v));
      } else if (!on && v.wanted) {
        v.hush();
      }
    }
  }

  /// [v] comes in while the others play on.
  Future<void> _join(AudioVoice v) async {
    final turn = _turn;
    bool dropped() => turn != _turn || !v.wanted || !linked;
    v.wanted = v.joining = true;
    if (!await _load(v)) {
      v.joining = false;
      // Nothing else to wait for here.
      if (turn == _turn && playing && linked && _isOver(now)) _goOn(now);
      return;
    }
    if (dropped()) return;
    Duration here() {
      final step = now;
      final other = _leading;
      final t = other == null ? position : step.timeOf(other, other.position);
      return step.within(v, t);
    }

    // Seeking takes a moment, in which the others go on: ready a bit ahead,
    // it waits for them there.
    var at = here();
    final waits = _leading != null && at > const Duration(milliseconds: 60);
    if (waits) at += const Duration(milliseconds: 300) * heardSpeed;
    v.cue(at < Duration.zero ? Duration.zero : at);
    if (waits) {
      final left = (at - here()) * (1 / heardSpeed);
      if (left > Duration.zero) await Future<void>.delayed(left);
      if (dropped()) return;
    }
    v
      ..joining = false
      ..play();
  }

  /// Brings any audio that has drifted from [lead] back in step.
  void _keepInStep(AudioStep step, AudioVoice lead) {
    final at = step.timeOf(lead, lead.position);
    for (final v in step.voices) {
      if (v == lead || !v.leads) continue;
      final behind = step.within(v, at) - v.position;
      if (behind.abs() > _far) {
        v.jump(step.within(v, at));
      } else if (behind.abs() > _near) {
        v.catchUp(behind);
      }
    }
  }

  /// The system pauses the sound. In the loop's rest no player is there to
  /// be paused, and the next round would sound over the call, or out loud
  /// once the headphones are pulled out.
  void _systemPauses(SystemPause what) {
    if (what == SystemPause.ends) {
      if (_goesOn) play();
    } else if (_restLeft > Duration.zero) {
      _halt();
      _heldBySystem = true;
      _goesOn = what == SystemPause.begins;
      _notify();
    } else if (what == SystemPause.unplugged) {
      _goesOn = false;
    }
  }

  /// [v]'s player ended, or stopped or went on without being asked: the
  /// system pauses it for a call or when headphones are pulled out, and
  /// plays it on after the call.
  void _stateChanged(AudioVoice v) {
    if (_disposed || _starting || v.joining || !_voices.contains(v)) return;
    if (v.failed) {
      if (playing && _isOver(now)) _goOn(now, brokeOff: true);
      return _notify();
    }
    if (playing && v.wanted && v.completed) return _beat();
    if (playing && v.wanted && !v.playing) {
      _halt();
      _heldBySystem = true;
      final turn = _turn;
      // It pauses each of them. Any left would play on alone.
      Timer(const Duration(milliseconds: 300), () {
        if (turn != _turn || _disposed) return;
        for (final v in _voices) {
          if (v.playing) v.hush();
        }
      });
      _notify();
    } else if (!playing && v.playing) {
      // Paused by the user while the system held it: it stays paused.
      _heldBySystem ? play() : v.hush();
    }
  }
}
