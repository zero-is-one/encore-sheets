import 'package:crisp_notation_core/crisp_notation_core.dart';

/// [score] with as many bars in every part, as drawing them together
/// needs: parts that stop early get bars of rest up to the end of the
/// longest. Throws [FormatException] when the bars the parts do have
/// don't line up either, as then it isn't the end that's missing.
MultiPartScore withEvenBars(MultiPartScore score) {
  final parts = score.parts;
  final longest = parts.reduce(
    (a, b) => b.measures.length > a.measures.length ? b : a,
  );
  if (parts.every((p) => p.measures.length == longest.measures.length)) {
    return score;
  }
  return MultiPartScore(
    [
      for (final (i, part) in parts.indexed)
        part.measures.length == longest.measures.length
            ? part
            : _padded(part, longest, 'rest$i'),
    ],
    brackets: score.brackets,
    barlineGroups: score.barlineGroups,
    partialParts: score.partialParts,
    crossStaffChords: score.crossStaffChords,
  );
}

/// [part] with bars of rest for those only [longest] has, named [id].
Score _padded(Score part, Score longest, String id) {
  var time = longest.timeSignature;
  var partTime = part.timeSignature;
  var key = longest.keySignature;
  var partKey = part.keySignature;
  final measures = [...part.measures];
  for (final (i, bar) in longest.measures.indexed) {
    time = bar.timeChange ?? time;
    if (i < part.measures.length) {
      final own = part.measures[i];
      partTime = own.timeChange ?? partTime;
      key = bar.keyChange ?? key;
      partKey = own.keyChange ?? partKey;
      if (_barLength(time) != _barLength(partTime) ||
          own.multiRest != bar.multiRest ||
          own.pickup != bar.pickup) {
        throw const FormatException('the parts have different bars');
      }
      continue;
    }
    measures.add(
      Measure(
        bar.multiRest == null
            ? [RestElement(_wholeBar(_barLength(time)), id: '$id-$i')]
            : const [],
        // One in another key (a transposing instrument) keeps its own.
        keyChange: key == partKey ? bar.keyChange : null,
        timeChange: bar.timeChange,
        startRepeat: bar.startRepeat,
        endRepeat: bar.endRepeat,
        volta: bar.volta,
        voltaNumbers: bar.voltaNumbers,
        voltaText: bar.voltaText,
        voltaOpenEnd: bar.voltaOpenEnd,
        multiRest: bar.multiRest,
        barline: bar.barline,
        pickup: bar.pickup,
        actualDuration: bar.actualDuration,
      ),
    );
  }
  return part.copyWith(measures: measures);
}

/// How long a bar in [time] is; 4/4 when the file names none.
Fraction _barLength(TimeSignature? time) =>
    (time ?? TimeSignature.fourFour).toFraction();

/// A rest of a whole bar of [length]: a whole rest where no one rest is as
/// long, as is usual in any meter.
NoteDuration _wholeBar(Fraction length) {
  for (final base in DurationBase.values) {
    for (var dots = 0; dots <= 2; dots++) {
      final rest = NoteDuration(base, dots: dots);
      if (rest.toFraction() == length) return rest;
    }
  }
  return NoteDuration.whole;
}
