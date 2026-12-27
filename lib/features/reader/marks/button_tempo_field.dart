import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../practice/beat_notes.dart';
import '../practice/metronome.dart';
import '../practice/metronome_strips.dart';
import 'panel_parts.dart';
import 'score_marks.dart';

/// A tempo button's setting: its number, with the note it counts in front
/// where that isn't a quarter, and both notes to pick from in 6/8, 9/8 and
/// 12/8. Typing goes to [onChanged], another note to [onRecordedChange].
class ButtonTempoField extends StatefulWidget {
  const ButtonTempoField({
    required this.button,
    required this.meter,
    required this.onChanged,
    required this.onRecordedChange,
    super.key,
  });

  final PageButton button;

  /// On top of the score's time signature (the metronome's).
  final int meter;
  final ValueChanged<VoidCallback> onChanged;
  final ValueChanged<VoidCallback> onRecordedChange;

  @override
  State<ButtonTempoField> createState() => _ButtonTempoFieldState();
}

class _ButtonTempoFieldState extends State<ButtonTempoField> {
  /// The number before the note was changed, to go back to exactly.
  String? _before;

  /// Counts in the other note, at the same speed.
  void _setDotted(bool dotted) {
    final b = widget.button;
    if (dotted == b.dottedBeat) return;
    final was = b.value;
    final bpm = int.tryParse(was.trim());
    final before = _before;
    widget.onRecordedChange(() {
      b.dottedBeat = dotted;
      if (before != null) {
        b.value = before;
      } else if (bpm != null) {
        b.value = '${Metronome.inOtherBeat(bpm, dotted: dotted)}';
      }
    });
    setState(() => _before = before == null && bpm != null ? was : null);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.button;
    final unit = BeatUnit.of(widget.meter, dotted: b.dottedBeat);
    final field = PanelField(
      value: b.value,
      hint: context.l10n.marksValueBpmHint,
      keyboard: TextInputType.number,
      onChanged: (v) {
        _before = null;
        widget.onChanged(() => b.value = v);
      },
    );
    if (unit == BeatUnit.quarter) return field;
    return Row(
      // As in print, in every language.
      textDirection: TextDirection.ltr,
      spacing: 10,
      children: [
        if (BeatUnit.hasChoice(widget.meter))
          ChoiceStrip(
            shrink: true,
            children: [
              BeatChoice(
                dotted: b.dottedBeat,
                onChanged: _setDotted,
                width: 48,
                height: 36,
              ),
            ],
          )
        else
          BeatNotes(count: 1, unit: unit, color: EncoreColors.textSecondary),
        Text(
          '=',
          style: EncoreText.sans(
            size: TextSize.subhead,
            color: EncoreColors.textSecondary,
          ),
        ),
        Expanded(child: field),
      ],
    );
  }
}
