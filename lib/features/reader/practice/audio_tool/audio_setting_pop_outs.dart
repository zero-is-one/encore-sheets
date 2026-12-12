import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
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

/// Semitones, cents and speed, each a slider with − and +, speed presets,
/// and Reset.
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
          title: l10n.audioPitchSpeed,
          onDone: close,
          action: TextButton(
            onPressed: t.adjusted ? t.resetAdjustments : null,
            child: Text(l10n.commonReset),
          ),
        ),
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

/// The loop: on/off (keeping its points), the start and end each moved a
/// second at a time or set to the play head, and Clear.
class LoopPopOut extends StatelessWidget {
  const LoopPopOut({required this.track, required this.close, super.key});

  final AudioTrack track;
  final VoidCallback close;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = track;
    const second = Duration(seconds: 1);
    Widget point(String label, Duration? at, ValueChanged<Duration> set) {
      final time = at == null ? '–' : formatDuration(at);
      Widget nudge(String text, String tip, Duration by) => Tooltip(
        message: tip,
        child: SizedBox(
          width: 44,
          height: 40,
          child: Tap(
            onTap: at == null ? null : () => set(at + by),
            radius: 0,
            child: Center(
              child: Text(
                text,
                style: EncoreText.sans(size: TextSize.footnote),
              ),
            ),
          ),
        ),
      );
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            SizedBox(
              width: 58,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                  Text(
                    time,
                    style: EncoreText.sans(
                      size: TextSize.subhead,
                      weight: FontWeight.w600,
                      color: EncoreColors.amber,
                    ),
                  ),
                ],
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ColoredBox(
                color: EncoreColors.fillRaised,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    nudge(
                      l10n.audioEarlier,
                      l10n.audioEarlierLabel(label),
                      -second,
                    ),
                    nudge(l10n.audioLater, l10n.audioLaterLabel(label), second),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SoftButton(
                label: l10n.audioSetToNow(formatDuration(t.position)),
                height: 40,
                radius: 10,
                fontSize: 12,
                horizontal: 8,
                onTap: () => set(t.position),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopOutHeader(title: l10n.audioLoop, onDone: close),
        ToggleRow(
          title: l10n.audioLoopRepeat,
          detail: l10n.audioLoopRepeatDetail,
          value: t.loopOn,
          onTap: () => t.setLoopOn(!t.loopOn),
        ),
        const SizedBox(height: 4),
        point(l10n.audioLoopStart, t.loopA, t.setLoopStart),
        point(l10n.audioLoopEnd, t.loopB, t.setLoopEnd),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: EncoreColors.fillFaint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            t.looping ? l10n.audioLoopHintOn : l10n.audioLoopHintOff,
            style: EncoreText.sans(
              size: TextSize.caption,
              height: 1.4,
              color: EncoreColors.textSecondary,
            ),
          ),
        ),
        if (t.loopA != null || t.loopB != null)
          TextButton(
            onPressed: t.clearLoop,
            style: TextButton.styleFrom(foregroundColor: EncoreColors.rose),
            child: Text(l10n.audioLoopClear),
          ),
      ],
    );
  }
}

/// The audio's own volume.
class VolumePopOut extends StatelessWidget {
  const VolumePopOut({required this.track, required this.close, super.key});

  final AudioTrack track;
  final VoidCallback close;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = track;
    final percent = (t.volume * 100).round();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopOutHeader(title: l10n.audioVolume, onDone: close),
        Row(
          children: [
            RoundIconButton(
              tooltip: l10n.audioQuieter,
              icon: TablerIcons.volume_2,
              size: 40,
              iconSize: 15,
              background: EncoreColors.fillRaised,
              onTap: () => t.setVolume(t.volume - 0.1),
            ),
            Expanded(
              child: AudioSlider(
                value: t.volume,
                max: 1,
                onChanged: t.setVolume,
              ),
            ),
            RoundIconButton(
              tooltip: l10n.audioLouder,
              icon: TablerIcons.volume,
              size: 40,
              iconSize: 15,
              background: EncoreColors.fillRaised,
              onTap: () => t.setVolume(t.volume + 0.1),
            ),
          ],
        ),
        Center(
          child: Text(
            l10n.audioPercent('$percent'),
            style: EncoreText.sans(
              size: TextSize.body,
              weight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.audioVolumeDetail,
          style: EncoreText.sans(
            size: TextSize.caption,
            color: EncoreColors.textTertiary,
          ),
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
