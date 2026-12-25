import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/audio/live_tone.dart';
import 'audio/pitch.dart';
import 'audio/wav.dart';
import 'instrument_key.dart';

/// The Tone tool's part of the practice tools: a steady note to tune
/// against, alone or as a drone with its fifth ([toneFifth]).
mixin ReferenceTone on ChangeNotifier {
  /// A4's pitch in Hz.
  int get referencePitch;

  /// Keeps the settings with the score.
  @protected
  void saveSettings();

  /// Note (index into [noteNames]) and octave of the reference tone, as
  /// the player's music writes it. So is the score's key, whose tonic it
  /// starts on.
  int toneNote = 9;
  int toneOctave = 4;

  /// The fifth above plays along.
  bool toneFifth = false;
  bool tonePlaying = false;
  late final _tone = LiveTone()..onLost = _toneLost;
  late final _fifth = LiveTone()..onLost = _toneLost;

  /// Another window sounds now.
  void _toneLost() {
    if (!tonePlaying) return;
    tonePlaying = false;
    soundTone();
    notifyListeners();
  }

  /// "A4" for the reference tone, as the player's music writes it.
  String get toneName => noteWithOctave(_writtenMidi);

  /// The notes the tone plays, as written: "A4", and "E5" with the fifth.
  List<String> get toneNames => _names(_writtenMidi);

  /// The notes as they sound ("G3", or "G3 + D4"), where they differ from
  /// [toneNames].
  String? get toneSounding =>
      instrumentKey.isConcert ? null : _names(_toneMidi).join(' + ');

  List<String> _names(int midi) => [
    noteWithOctave(midi),
    if (toneFifth) fifthAbove(midi),
  ];

  /// The reference tone's note as written and as it sounds (MIDI numbers).
  int get _writtenMidi => 12 * (toneOctave + 1) + toneNote;
  int get _toneMidi => _writtenMidi - instrumentKey.writtenAbove;

  /// Frequency of the reference tone in Hz, from [referencePitch] (A4).
  double get toneHz => midiHz(_toneMidi, a4: referencePitch.toDouble());

  /// Frequency of its fifth: a pure one (3:2), not a piano's, which is
  /// 2 cents narrower and beats. The drone is there to tune beats away.
  double get toneFifthHz => toneHz * 3 / 2;

  void setToneNote(int note) {
    toneNote = note;
    toneChanged();
  }

  void setToneOctave(int octave) {
    toneOctave = octave.clamp(2, 6);
    toneChanged();
  }

  void toggleToneFifth() {
    toneFifth = !toneFifth;
    toneChanged();
  }

  void toggleTone() {
    tonePlaying = !tonePlaying;
    soundTone();
    notifyListeners();
  }

  /// A setting the tone follows was changed.
  @protected
  void toneChanged() {
    soundTone();
    notifyListeners();
    saveSettings();
  }

  /// Makes what sounds match the settings. A playing tone glides to a new
  /// pitch without stopping.
  @protected
  void soundTone() {
    if (tonePlaying) {
      unawaited(_tone.play(toneHz));
    } else {
      _tone.stop();
    }
    if (tonePlaying && toneFifth) {
      unawaited(_fifth.play(toneFifthHz));
    } else {
      _fifth.stop();
    }
  }

  /// Opens the output and makes the tones, so Play tone sounds at once.
  Future<void> prepareTone() async {
    await _tone.prepare();
    if (toneFifth) await _fifth.prepare();
  }

  @protected
  void disposeTone() {
    unawaited(_tone.dispose());
    unawaited(_fifth.dispose());
  }
}
