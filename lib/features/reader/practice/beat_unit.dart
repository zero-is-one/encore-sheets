import 'package:flutter/foundation.dart';

import '../../../core/l10n/l10n.dart';

/// The note one beat of the metronome is: a quarter in 2/4 to 5/4, an
/// eighth in 7/8, and in 6/8, 9/8 and 12/8 an eighth or a dotted quarter,
/// as the player chooses ([hasChoice]).
enum BeatUnit {
  quarter('♩'),
  eighth('♪'),
  dottedQuarter('♩.');

  const BeatUnit(this.sign);

  /// The note as text.
  final String sign;

  /// Whether the time signature with [meter] on top splits into dotted
  /// quarters.
  static bool hasChoice(int meter) => const {6, 9, 12}.contains(meter);

  /// The beat of the time signature with [meter] on top: [dotted] where
  /// there's a choice.
  static BeatUnit of(int meter, {required bool dotted}) => hasChoice(meter)
      ? (dotted ? dottedQuarter : eighth)
      : meter == 7
      ? eighth
      : quarter;

  /// Beats in a bar of the time signature with [meter] on top.
  int beatsIn(int meter) => this == dottedQuarter ? meter ~/ 3 : meter;

  /// The clicks a beat can have, its own included.
  List<int> get clicks =>
      this == dottedQuarter ? const [1, 3, 6] : const [1, 2, 3, 4];

  /// The first of [clicks] that's at least [count], or the most.
  int nearestClicks(int count) =>
      clicks.firstWhere((c) => c >= count, orElse: () => clicks.last);

  /// The clicks closest to [count] in a beat that was [was]: the same notes
  /// where there are any.
  int clicksFrom(BeatUnit was, int count) {
    if ((was == dottedQuarter) == (this == dottedQuarter)) return count;
    return switch ((was, this)) {
      _ when count == 1 => 1,
      (eighth, _) => 6,
      (_, eighth) => count == 3 ? 1 : 2,
      (quarter, _) => count == 4 ? 6 : 3,
      _ => count == 3 ? 2 : 4,
    };
  }

  /// A tempo in this beat, as in print: "♩. = 120".
  String mark(int bpm) => '$sign = $bpm';

  String label(AppLocalizations l10n) => switch (this) {
    quarter => l10n.metronomeQuarter,
    eighth => l10n.metronomeEighth,
    dottedQuarter => l10n.metronomeDottedQuarter,
  };
}

/// Tempo marking for [bpm] beats of [unit] in the time signature with
/// [meter] on top. In 6/8, 9/8 and 12/8 it goes by the dotted quarter
/// whichever the beat is, so one speed has one name. Italian musical terms,
/// the same in every language, so not localized.
String tempoNameOf(int bpm, BeatUnit unit, int meter) {
  final felt = unit == BeatUnit.eighth && BeatUnit.hasChoice(meter)
      ? bpm / 3
      : bpm;
  return switch (felt) {
    < 60 => 'Largo',
    < 76 => 'Adagio',
    < 108 => 'Andante',
    < 120 => 'Moderato',
    < 168 => 'Allegro',
    _ => 'Presto',
  };
}

/// A tempo as it was before a switch of beat ran into the slowest or the
/// fastest there is.
@immutable
class TempoBefore {
  const TempoBefore(this.unit, this.bpm);

  final BeatUnit unit;
  final int bpm;
}
