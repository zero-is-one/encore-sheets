import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'practice_tools.dart';
import 'track_parts.dart';

/// Track: the score's linked recording. Title and time, a scrub slider,
/// −10 s / play / +10 s, speed and pitch, an A–B loop, "Record page cues"
/// with the cues beneath, and "Keep playing across scores". Space plays
/// and pauses while the panel has focus. Silent: only the play head moves.
class TrackPanel extends StatelessWidget {
  const TrackPanel({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final t = tools.track;
    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.space) {
          tools.toggleTrack();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: t.linked ? _player(t) : _empty(t),
    );
  }

  Widget _empty(AudioTrack t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(
          TablerIcons.headphones,
          size: 26,
          color: EncoreColors.white(0.3),
        ),
        const SizedBox(height: 12),
        Text(
          'No track linked',
          style: EncoreText.sans(size: 14, weight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Play along with a recording or backing track.',
          textAlign: TextAlign.center,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
        ),
        const SizedBox(height: 14),
        SoftButton(
          icon: TablerIcons.link,
          label: 'Link a recording…',
          height: 36,
          radius: 18,
          fontSize: 12.5,
          onTap: () => tools.linkTrack(),
        ),
      ],
    ),
  );

  Widget _player(AudioTrack t) {
    final seconds = t.length.inMilliseconds / 1000;
    final pitch = t.pitch == 0
        ? '0 st'
        : '${t.pitch > 0 ? '+' : '−'}${t.pitch.abs()} st';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                t.name!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.serif(size: 20, height: 1.1),
              ),
            ),
            Text(
              '${formatDuration(t.position)} / ${formatDuration(t.length)}',
              style: EncoreText.sans(
                size: 12,
                weight: FontWeight.w500,
                color: t.playing ? EncoreColors.amber : EncoreColors.white(0.6),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 4,
            activeTrackColor: EncoreColors.amber,
            inactiveTrackColor: EncoreColors.white(0.15),
            thumbColor: Colors.white,
            overlayColor: EncoreColors.amber.withValues(alpha: 0.15),
          ),
          child: Slider(
            value: (t.position.inMilliseconds / 1000).clamp(0, seconds),
            max: seconds,
            onChanged: (v) =>
                t.seek(Duration(milliseconds: (v * 1000).round())),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 18,
          children: [
            RoundIconButton(
              icon: TablerIcons.rewind_backward_10,
              size: 40,
              iconSize: 16,
              background: EncoreColors.white(0.08),
              onTap: () => t.skip(-AudioTrack.skipBy),
            ),
            RoundIconButton(
              icon: t.playing
                  ? TablerIcons.player_pause_filled
                  : TablerIcons.player_play_filled,
              size: 56,
              iconSize: 20,
              background: EncoreColors.amber,
              foreground: EncoreColors.ink,
              onTap: tools.toggleTrack,
            ),
            RoundIconButton(
              icon: TablerIcons.rewind_forward_10,
              size: 40,
              iconSize: 16,
              background: EncoreColors.white(0.08),
              onTap: () => t.skip(AudioTrack.skipBy),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          spacing: 16,
          children: [
            Expanded(
              child: TrackStepper(
                label: 'Speed',
                value: '${t.speed.toStringAsFixed(2)}×',
                highlight: (t.speed - 1).abs() > 0.001,
                onStep: (d) => t.setSpeed(t.speed + d * AudioTrack.speedStep),
              ),
            ),
            Expanded(
              child: TrackStepper(
                label: 'Pitch',
                value: pitch,
                highlight: t.pitch != 0,
                onStep: (d) => t.setPitch(t.pitch + d),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TrackLoopChips(track: t),
        const SizedBox(height: 10),
        TrackCues(track: t),
        TrackSetting(
          icon: TablerIcons.arrows_exchange,
          title: 'Keep playing across scores',
          detail: 'Don’t stop when another score opens',
          value: t.keepPlayingAcrossScores,
          onTap: () => t.setKeepPlaying(!t.keepPlayingAcrossScores),
        ),
      ],
    );
  }
}
