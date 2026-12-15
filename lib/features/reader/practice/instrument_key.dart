import 'package:flutter/foundation.dart';

import 'audio/pitch.dart';

/// Instrument in: the key the player's instrument is in. App-wide, saved
/// with the preferences (`PrefsStore`): it belongs to the player, not the
/// score.
final instrumentKey = InstrumentKey();

/// An instrument's key, as the note its written C sounds (an index into
/// [noteNames]; 0, C, changes nothing). The tuner and the tone name notes
/// as the player's music writes them.
class InstrumentKey extends ValueNotifier<int> {
  InstrumentKey() : super(0);

  /// "B♭".
  String get name => noteNames[value];

  /// Notes are written as they sound (an instrument in C).
  bool get isConcert => value == 0;

  /// Semitones from the sounding note up to the written one. The written
  /// note is always the higher, by less than an octave: up a tone in B♭,
  /// a fifth in F and a sixth in E♭.
  int get writtenAbove => (12 - value) % 12;

  /// The next key up ([by] 1) or down (-1), past B to C again.
  void step(int by) => value = (value + by) % 12;

  /// Reads a saved value; C for anything else.
  void restore(Object? saved) =>
      value = saved is int && saved >= 0 && saved < 12 ? saved : 0;
}
