import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../practice_tools.dart';
import 'pop_out.dart';

/// "+2", "−3", "±0".
String signed(int v) => v > 0 ? '+$v' : (v < 0 ? '−${-v}' : '±0');

/// Speed as a whole percentage ("75").
String speedPercent(double speed) => '${(speed * 100).round()}';

/// Semitones and cents (where the player can change them) and speed, each a
/// slider with − and +, speed presets, and Reset.
class PitchSpeedPopOut extends StatelessWidget {
  const PitchSpeedPopOut({required this.track, required this.close, super.key});

  final AudioTrack track;
  final VoidCallback close;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = track;
    Widget preset(String label, double v) {
      final on = (t.speed - v).abs() < 0.001;
      return Expanded(
        child: Tap(
          onTap: () => t.setSpeed(v),
          radius: 10,
          color: on ? EncoreColors.amber : Colors.transparent,
          border: Border.all(
            color: on ? EncoreColors.amber : EncoreColors.border,
          ),
          child: SizedBox(
            height: 36,
            child: Center(
              child: Text(
                label,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: FontWeight.w600,
                  color: on ? EncoreColors.ink : EncoreColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopOutHeader(
          title: AudioVoice.canPitch ? l10n.audioPitchSpeed : l10n.audioSpeed,
          onDone: close,
          action: TextButton(
            onPressed: t.adjusted ? t.resetAdjustments : null,
            child: Text(l10n.commonReset),
          ),
        ),
        if (AudioVoice.canPitch) ...[
          AdjustRow(
            label: l10n.audioSemitones,
            value: signed(t.pitch),
            highlight: t.pitch != 0,
            slider: t.pitch.toDouble(),
            min: AudioTrack.minPitch.toDouble(),
            max: AudioTrack.maxPitch.toDouble(),
            onSlide: (v) => t.setPitch(v.round()),
            onStep: (d) => t.setPitch(t.pitch + d),
            hint: l10n.audioSemitonesHint,
          ),
          AdjustRow(
            label: l10n.audioCents,
            value: signed(t.cents),
            highlight: t.cents != 0,
            slider: t.cents.toDouble(),
            min: AudioTrack.minCents.toDouble(),
            max: AudioTrack.maxCents.toDouble(),
            onSlide: (v) => t.setCents(v.round()),
            onStep: (d) => t.setCents(t.cents + d * AudioTrack.centsStep),
            hint: l10n.audioCentsHint,
          ),
        ],
        AdjustRow(
          label: l10n.audioSpeed,
          value: l10n.audioPercent(speedPercent(t.speed)),
          highlight: t.speed != 1,
          slider: t.speed,
          min: AudioTrack.minSpeed,
          max: AudioTrack.maxSpeed,
          onSlide: t.setSpeed,
          onStep: (d) => t.setSpeed(t.speed + d * AudioTrack.speedStep),
          hint: l10n.audioSpeedHint,
        ),
        Row(
          spacing: 6,
          children: [
            preset(l10n.audioSpeedHalf, 0.5),
            preset(l10n.audioSpeedThreeQuarters, 0.75),
            preset(l10n.audioSpeedNormal, 1),
            preset(l10n.audioSpeedDouble, 2),
          ],
        ),
      ],
    );
  }
}

/// Staying on the score, turning pages with the audio (with how many turns
/// it has learnt, and Clear), and playing on across scores.
class WhilePlayingPopOut extends StatelessWidget {
  const WhilePlayingPopOut({
    required this.track,
    required this.close,
    super.key,
  });

  final AudioTrack track;
  final VoidCallback close;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = track;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopOutHeader(title: l10n.audioWhilePlaying, onDone: close),
        ToggleRow(
          title: l10n.audioStayOnScore,
          detail: l10n.audioStayOnScoreDetail,
          value: t.stayOnScore,
          onTap: () => t.setStayOnScore(!t.stayOnScore),
        ),
        ToggleRow(
          title: l10n.audioTurnPages,
          detail: l10n.audioTurnPagesDetail,
          value: t.turnPages,
          onTap: () => t.setTurnPages(!t.turnPages),
          extra: t.turnPages
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.audioTurnsLearnt(t.cues.length),
                          style: EncoreText.sans(
                            size: TextSize.caption,
                            color: EncoreColors.amber,
                          ),
                        ),
                      ),
                      if (t.cues.isNotEmpty)
                        SoftButton(
                          label: l10n.audioClearTurns,
                          height: 32,
                          radius: 8,
                          fontSize: 11.5,
                          horizontal: 10,
                          onTap: t.clearCues,
                        ),
                    ],
                  ),
                )
              : null,
        ),
        ToggleRow(
          title: l10n.trackKeepPlaying,
          detail: l10n.trackKeepPlayingDetail,
          value: t.keepPlayingAcrossScores,
          onTap: () => t.setKeepPlaying(!t.keepPlayingAcrossScores),
        ),
      ],
    );
  }
}
