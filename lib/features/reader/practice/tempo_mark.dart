import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'beat_notes.dart';
import 'metronome.dart';

/// The metronome's tempo in big digits, smaller on its [card]. Where the beat isn't a
/// quarter its note comes first, as in print ("♩. = 120"): a tempo without
/// one is always in quarters.
class TempoMark extends StatelessWidget {
  const TempoMark({required this.metronome, this.card = false, super.key});

  final Metronome metronome;

  /// On the card on the page, not in the panel.
  final bool card;

  @override
  Widget build(BuildContext context) {
    final m = metronome;
    final size = card ? TextSize.display : TextSize.numeral;
    final number = Text(
      '${m.bpm}',
      maxLines: 1,
      style: EncoreText.sans(size: size, weight: FontWeight.w600, height: 1),
    );
    if (m.unit == BeatUnit.quarter) return number;
    return Semantics(
      label: context.l10n.metronomeNoteTempo(m.unit.label(context.l10n), m.bpm),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          // Written this way round in every language.
          textDirection: TextDirection.ltr,
          spacing: size / 6,
          children: [
            BeatNotes(
              count: 1,
              unit: m.unit,
              height: size * 0.86,
              color: Colors.white,
            ),
            Text(
              '=',
              style: EncoreText.sans(
                size: card ? TextSize.title : TextSize.headline,
                weight: FontWeight.w500,
                height: 1,
                color: EncoreColors.textSecondary,
              ),
            ),
            number,
          ],
        ),
      ),
    );
  }
}
