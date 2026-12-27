import 'dart:async';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/audio/audio_engine.dart';
import 'beat_unit.dart';
import 'metronome_clicks.dart';

export 'beat_unit.dart';

/// Metronome state: tempo, time signature, quieter clicks between the beats
/// ([subdivision]), Start / Stop, how it keeps time
/// ([sound] clicks and / or [flash] of the page border), tap tempo, count
/// in (N lead-in bars before the music, then on as normal) and autoturn
/// (turn the page every N beats of the music, via [onAutoTurn]). The audio
/// engine plays each beat's click on its exact sample, so the clicks keep
/// steady time; the beat counter follows a timer started with them.
class Metronome extends ChangeNotifier {
  Metronome() {
    AudioEngine.shared.onLost.add(_lost);
  }

  static const minBpm = 30;
  static const maxBpm = 240;
  // A new score starts in common time at a middling tempo.
  int bpm = 120;

  /// The top of the time signature: 6 in 6/8.
  int meter = 4;

  /// In 6/8, 9/8 and 12/8 a beat is a dotted quarter, not an eighth. Kept,
  /// but not used, in other time signatures.
  bool dottedBeat = false;

  /// The note a beat is; [bpm] counts these.
  BeatUnit get unit => BeatUnit.of(meter, dotted: dottedBeat);

  /// Beats in a bar: 6 or 2 in 6/8, by its [unit].
  int get beatsPerBar => unit.beatsIn(meter);

  /// Clicks in each beat, the beat's own included, one of its [unit]'s
  /// [BeatUnit.clicks]: 1 is the beats only, 2, 3 and 4 split it into
  /// eighths, triplets and sixteenths (one step shorter where the beat is an
  /// eighth), and 3 and 6 a dotted quarter into eighths and sixteenths.
  int subdivision = 1;

  /// How it was before [setDottedBeat], to go back to exactly while nothing
  /// else has changed.
  ({int bpm, int subdivision, int beatsPerPage})? _before;

  /// The tempo before [setDottedBeat] ran into [minBpm] or [maxBpm], which
  /// changed the speed; null once the tempo is set again.
  TempoBefore? get limitedFrom => _limitedFrom;
  TempoBefore? _limitedFrom;

  bool running = false;

  /// Keep time with a click.
  bool sound = true;

  /// Keep time with a pulsing border around the score.
  bool flash = false;

  /// 0-based beat within the bar while running.
  int beat = 0;

  /// 0-based part of the [beat] being played, of its [subdivision]. Apart
  /// from this object's own listeners, which would all rebuild on each.
  final part = ValueNotifier(0);

  /// Beats since it started, the count-in's included.
  int beatsCounted = 0;

  /// Start with [countInBars] bars of lead-in clicks.
  bool countIn = false;
  int countInBars = 2;

  /// Beats of count-in in this run, fixed as it starts.
  int _leadIn = 0;

  /// Running and still clicking the count-in's lead-in bars.
  bool get countingIn => running && beatsCounted < _leadIn;

  /// The bar of the count-in being clicked, from 1.
  int get countInBar => beatsCounted ~/ beatsPerBar + 1;

  /// Bars in this run's count-in.
  int get countInLength => _leadIn ~/ beatsPerBar;

  bool autoturn = false;

  /// Beats on each page before autoturn turns it.
  int beatsPerPage = 64;

  /// Turns the page (set by the reader).
  VoidCallback? onAutoTurn;

  /// Called when a setting changes (tempo, metre, how it keeps time, count
  /// in, autoturn), not on each beat, so the reader can save them with the
  /// score.
  VoidCallback? onSettingsChanged;

  void _changed() {
    notifyListeners();
    onSettingsChanged?.call();
  }

  /// Settings saved with a score, as JSON.
  Map<String, Object?> toJson() => {
    'bpm': bpm,
    'meter': meter,
    'dottedBeat': dottedBeat,
    'subdivision': subdivision,
    'sound': sound,
    'flash': flash,
    'countIn': countIn,
    'countInBars': countInBars,
    'autoturn': autoturn,
    'beatsPerPage': beatsPerPage,
  };

  /// Restores settings saved by [toJson]; missing ones keep their default.
  /// Running, it goes on at the new tempo.
  void restore(Map<String, Object?> j) {
    final was = (bpm, meter, unit, sound);
    _switched();
    meter = ((j['meter'] as int?) ?? meter).clamp(1, 16);
    dottedBeat = j['dottedBeat'] as bool? ?? dottedBeat;
    var tempo = (j['bpm'] as int?) ?? bpm;
    // Eighths faster than it goes, from another app: in dotted quarters.
    if (tempo > maxBpm && unit == BeatUnit.eighth && canChooseBeat) {
      dottedBeat = true;
      tempo = inOtherBeat(tempo, dotted: true);
    }
    bpm = tempo.clamp(minBpm, maxBpm);
    final parts = subdivision;
    subdivision = unit.nearestClicks((j['subdivision'] as int?) ?? subdivision);
    sound = j['sound'] as bool? ?? sound;
    flash = j['flash'] as bool? ?? flash;
    countIn = j['countIn'] as bool? ?? countIn;
    countInBars = ((j['countInBars'] as int?) ?? countInBars).clamp(1, 16);
    autoturn = j['autoturn'] as bool? ?? autoturn;
    beatsPerPage = ((j['beatsPerPage'] as int?) ?? beatsPerPage).clamp(1, 999);
    if (running && was != (bpm, meter, unit, sound)) {
      _click();
    } else if (running && parts != subdivision) {
      _subdivide();
    }
    notifyListeners();
  }

  Timer? _tick;
  final List<DateTime> _taps = [];

  final _voices = MetronomeVoices();

  /// Counts [part] within the beat.
  Timer? _partTick;

  /// The clock the beats are timed by, and when the [beat] began on it;
  /// null until they start.
  (Duration Function(), Duration)? _beatBegan;

  Duration get _beatLength => Duration(microseconds: 60e6 ~/ bpm);

  /// Counts starts and restarts, so a slow one that's been overtaken (or
  /// stopped) gives up.
  int _run = 0;

  /// Opens the audio output and loads the clicks, so Start sounds at once.
  /// Not while another window has the output.
  Future<void> prepare() => loadClicks(take: false);

  /// The output went to another window: the click stops, and the count
  /// with it.
  void _lost() {
    if (!_voices.lost()) return;
    if (running) toggle();
  }

  /// (Re)starts the beats and the click together from beat one, once the
  /// clicks are loaded, or stops both. Starting the beats first would run
  /// them ahead of a click that is still loading.
  void _click() {
    final run = ++_run;
    _tick?.cancel();
    _partTick?.cancel();
    _beatBegan = null;
    _voices.stop();
    beat = 0;
    part.value = 0;
    // Back to beat one mid count-in (a new tempo or metre): the count-in
    // starts again, so it ends on a bar line.
    if (countingIn) {
      beatsCounted = 0;
      _leadIn = countInBars * beatsPerBar;
    }
    if (running) unawaited(_begin(run));
  }

  /// Takes up a new [subdivision] while running: the beats go on as they
  /// were.
  void _subdivide() {
    _voices.clickBetween(subdivision);
    _countParts();
  }

  /// Counts [part] through the rest of the beat. A timer that comes late
  /// goes to the part it should be at.
  void _countParts() {
    _partTick?.cancel();
    final began = _beatBegan;
    if (began == null || subdivision == 1) {
      part.value = 0;
      return;
    }
    final (now, start) = began;
    final length = _beatLength;
    final gone = now() - start;
    final at = (gone.inMicroseconds * subdivision ~/ length.inMicroseconds)
        .clamp(0, subdivision - 1);
    part.value = at;
    if (at == subdivision - 1) return;
    // To the next whole millisecond, so it never wakes just before the part.
    final next = length.inMicroseconds * (at + 1) / subdivision;
    final wait = ((next - gone.inMicroseconds) / 1000).ceil();
    _partTick = Timer(Duration(milliseconds: wait), _countParts);
  }

  Future<void> _begin(int run) async {
    final sources = sound ? await loadClicks() : null;
    if (run != _run) return;
    if (sources != null) {
      final start = _voices.start(
        sources,
        beats: beatsPerBar,
        length: _beatLength,
      );
      _voices.clickBetween(subdivision);
      // The counter starts with the first click.
      _tick = Timer(MetronomeVoices.lead, () => _startTicking(from: start));
    } else {
      _startTicking();
    }
  }

  /// Tempo marking for [bpm].
  String get tempoName => tempoNameOf(bpm, unit, meter);

  void setBpm(int value) {
    _switched(taps: false);
    bpm = value.clamp(minBpm, maxBpm);
    if (running) _click();
    _changed();
  }

  /// Sets a tempo in the beat it was written for: [dotted] counts only where
  /// there's a choice.
  void setTempo(int value, {required bool dotted}) {
    setDottedBeat(dotted);
    setBpm(value);
  }

  /// Another time signature: the number stays, whatever its beat is.
  void setMeter(int value) {
    if (value == meter) return;
    final was = unit;
    _switched();
    meter = value;
    subdivision = unit.clicksFrom(was, subdivision);
    beat = 0;
    if (running) _click();
    _changed();
  }

  /// The time signature lets the beat be an eighth or a dotted quarter.
  bool get canChooseBeat => BeatUnit.hasChoice(meter);

  /// [bpm] eighths as dotted quarters ([dotted]), or the other way round,
  /// as far as the metronome goes.
  static int inOtherBeat(int bpm, {required bool dotted}) =>
      _sameSpeed(bpm, dotted: dotted).clamp(minBpm, maxBpm);

  static int _sameSpeed(int bpm, {required bool dotted}) =>
      dotted ? (bpm / 3).round() : bpm * 3;

  /// Counts dotted quarters, or eighths again, with the music at the same
  /// speed: the tempo, the clicks between and autoturn's beats follow.
  /// Switched straight back, they're as they were.
  void setDottedBeat(bool on) {
    if (on == dottedBeat || !canChooseBeat) return;
    final was = unit;
    final bars = beatsPerPage / beatsPerBar;
    final now = (
      bpm: bpm,
      subdivision: subdivision,
      beatsPerPage: beatsPerPage,
    );
    final before = _before;
    _switched();
    dottedBeat = on;
    if (before != null) {
      bpm = before.bpm;
      subdivision = before.subdivision;
      beatsPerPage = before.beatsPerPage;
    } else {
      bpm = inOtherBeat(now.bpm, dotted: on);
      subdivision = unit.clicksFrom(was, subdivision);
      beatsPerPage = bars.round().clamp(1, 999 ~/ beatsPerBar) * beatsPerBar;
      _before = now;
      if (bpm != _sameSpeed(now.bpm, dotted: on)) {
        _limitedFrom = TempoBefore(was, now.bpm);
      }
    }
    if (running) {
      // What's been played of the page counts on in the new beats.
      if (!countingIn) {
        final played = beatsCounted - _leadIn;
        beatsCounted = on ? played ~/ 3 : played * 3;
        _leadIn = 0;
      }
      _click();
    }
    _changed();
  }

  /// The tempo or its beat is another: the way back is gone, and tapping
  /// starts over.
  void _switched({bool taps = true}) {
    _before = null;
    _limitedFrom = null;
    if (taps) _taps.clear();
  }

  void setSubdivision(int value) {
    final parts = unit.nearestClicks(value);
    if (parts == subdivision) return;
    _before = null;
    subdivision = parts;
    if (running) _subdivide();
    _changed();
  }

  /// Starts from the first beat (of the count-in, when it's on and
  /// [withCountIn]), or stops.
  void toggle({bool withCountIn = true}) {
    running = !running;
    beatsCounted = 0;
    _leadIn = running && countIn && withCountIn ? countInBars * beatsPerBar : 0;
    _click();
    notifyListeners();
  }

  void setSound(bool on) {
    sound = on;
    _click();
    _changed();
  }

  void setFlash(bool on) {
    flash = on;
    _changed();
  }

  /// Tap tempo: the average gap between the last few taps (within 2 s of
  /// each other) sets [bpm].
  void tap([DateTime? now]) {
    final t = now ?? DateTime.now();
    if (_taps.isNotEmpty &&
        t.difference(_taps.last) > const Duration(seconds: 2)) {
      _taps.clear();
    }
    _taps.add(t);
    if (_taps.length > 5) _taps.removeAt(0);
    if (_taps.length < 2) return;
    final gap =
        _taps.last.difference(_taps.first).inMicroseconds / (_taps.length - 1);
    setBpm((60e6 / gap).round());
  }

  void setCountIn({bool? on, int? bars}) {
    countIn = on ?? countIn;
    countInBars = (bars ?? countInBars).clamp(1, 16);
    _changed();
  }

  void setAutoturn({bool? on, int? beats}) {
    if (beats != null) _before = null;
    autoturn = on ?? autoturn;
    beatsPerPage = (beats ?? beatsPerPage).clamp(1, 999);
    _changed();
  }

  /// Autoturn's − / +: [bars] bar lines down or up, so it always lands on
  /// whole bars (64 beats in 3/4 steps up to 66, down to 63).
  void stepAutoturnBars(int bars) {
    final bar = beatsPerBar;
    final whole = bars > 0
        ? beatsPerPage ~/ bar + bars
        : (beatsPerPage - 1) ~/ bar + 1 + bars;
    final most = 999 ~/ bar;
    setAutoturn(beats: whole.clamp(1, most) * bar);
  }

  /// Counts the beats after the one at [from] on the engine's clock (now,
  /// on the app's own, without the click). Each is timed from there, not
  /// from the beat before: timers run to whole milliseconds, and what each
  /// one loses would add up until the count runs ahead of the click.
  void _startTicking({Duration? from}) {
    _tick?.cancel();
    final length = _beatLength;
    final app = clock.stopwatch()..start();
    Duration now() => from == null ? app.elapsed : AudioEngine.shared.now;
    final start = from ?? Duration.zero;
    final run = _run;
    var n = 0;
    void next() {
      n++;
      var wait = start + length * n - now();
      // Held up (the app was away): the beats missed are passed over, and
      // the count goes on with the click.
      if (wait < -length) {
        final missed = -wait.inMicroseconds ~/ length.inMicroseconds;
        n += missed;
        beat = (beat + missed) % beatsPerBar;
        final before = _pagesPlayed;
        beatsCounted += missed;
        // A page that ended among them still turns (once: [next] turns).
        if (autoturn && _pagesPlayed > before) {
          onAutoTurn?.call();
          // The turn stopped it: on to a setlist's next piece.
          if (run != _run) return;
        }
        wait += length * missed;
      }
      if (wait > length * 2) wait = length;
      _tick = Timer(wait.isNegative ? Duration.zero : wait, () {
        next();
        if (run != _run) return;
        // [next] is on to the beat after this one.
        _beatBegan = (now, start + length * (n - 1));
        _countParts();
        _onBeat();
      });
    }

    _beatBegan = (now, start);
    _countParts();
    next();
  }

  /// Pages' worth of the music's beats counted, from the end of the
  /// count-in.
  int get _pagesPlayed => math.max(0, beatsCounted - _leadIn) ~/ beatsPerPage;

  void _onBeat() {
    beat = (beat + 1) % beatsPerBar;
    beatsCounted++;
    // Autoturn counts the music's beats, from the end of the count-in.
    final played = beatsCounted - _leadIn;
    if (autoturn && played > 0 && played % beatsPerPage == 0) {
      onAutoTurn?.call();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    AudioEngine.shared.onLost.remove(_lost);
    _tick?.cancel();
    _partTick?.cancel();
    _run++;
    _voices.stop();
    part.dispose();
    super.dispose();
  }
}
