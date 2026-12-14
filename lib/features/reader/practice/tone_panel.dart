import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'practice_tools.dart';

/// The Tone tool: pick a note and octave and play it as a steady reference
/// tone to tune against, from the reference pitch shared with the tuner.
/// It keeps playing while another tool is shown.
class TonePanel extends StatelessWidget {
  const TonePanel({required this.tools, super.key});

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
            size: TextSize.hero,
            height: 1,
            color: t.tonePlaying ? EncoreColors.amber : Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.tunerHz(NumberFormat('0.0', l10n.localeName).format(t.toneHz)),
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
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
                  size: TextSize.footnote,
                  color: EncoreColors.textSecondary,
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
                  background: EncoreColors.fillRaised,
                  tooltip: delta < 0
                      ? l10n.tunerOctaveDown
                      : l10n.tunerOctaveUp,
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
        const SizedBox(height: 16),
        ReferencePitchRow(tools: t),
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
          color: on ? Colors.white : EncoreColors.fill,
          child: Center(
            child: Text(
              PracticeTools.noteNames[i],
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w500,
                color: on ? EncoreColors.ink : EncoreColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Tuning A4 = 440 Hz" (the score's) with − / +, under both the tuner and
/// the tone.
class ReferencePitchRow extends StatelessWidget {
  const ReferencePitchRow({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          context.l10n.tuningA4(tools.referencePitch),
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textSecondary,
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
            background: EncoreColors.fillRaised,
            tooltip: delta < 0
                ? context.l10n.tunerPitchDown
                : context.l10n.tunerPitchUp,
            onTap: () => tools.setReferencePitch(tools.referencePitch + delta),
          ),
        ),
    ],
  );
}
