import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'practice_tools.dart';

/// The tuner's Tone mode: pick a note and octave and play it as a steady
/// reference tone to tune against (silent until audio output is added).
class ToneControls extends StatelessWidget {
  const ToneControls({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = tools;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          t.toneName,
          style: EncoreText.serif(
            size: 56,
            height: 1,
            color: t.tonePlaying ? EncoreColors.amber : Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.tunerHz(NumberFormat('0.0', l10n.localeName).format(t.toneHz)),
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
        ),
        const SizedBox(height: 12),
        for (final row in [0, 6])
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              spacing: 4,
              children: [for (var i = row; i < row + 6; i++) _noteChip(i)],
            ),
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.tunerOctave(t.toneOctave),
                style: EncoreText.sans(
                  size: 12.5,
                  color: EncoreColors.white(0.7),
                ),
              ),
            ),
            for (final (icon, delta) in [
              (TablerIcons.minus, -1),
              (TablerIcons.plus, 1),
            ])
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: RoundIconButton(
                  icon: icon,
                  size: 32,
                  background: EncoreColors.white(0.08),
                  onTap: () => t.setToneOctave(t.toneOctave + delta),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        AmberButton(
          icon: t.tonePlaying
              ? TablerIcons.player_stop
              : TablerIcons.player_play,
          label: t.tonePlaying ? l10n.tunerStopTone : l10n.tunerPlayTone,
          height: 44,
          radius: 12,
          fontSize: 13.5,
          expand: true,
          onTap: t.toggleTone,
        ),
      ],
    );
  }

  Widget _noteChip(int i) {
    final on = i == tools.toneNote;
    return Expanded(
      child: SizedBox(
        height: 32,
        child: Tap(
          onTap: () => tools.setToneNote(i),
          radius: 8,
          color: on ? Colors.white : EncoreColors.white(0.06),
          child: Center(
            child: Text(
              PracticeTools.noteNames[i],
              style: EncoreText.sans(
                size: 12.5,
                weight: FontWeight.w500,
                color: on ? EncoreColors.ink : EncoreColors.white(0.75),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
