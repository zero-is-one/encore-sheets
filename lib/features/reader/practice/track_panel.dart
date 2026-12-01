import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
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
    final l10n = context.l10n;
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
      child: t.linked ? _player(l10n, t) : _empty(l10n),
    );
  }

  Widget _empty(AppLocalizations l10n) => Padding(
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
          l10n.trackNoneTitle,
          style: EncoreText.sans(size: 14, weight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.trackNoneBody,
          textAlign: TextAlign.center,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
        ),
        const SizedBox(height: 14),
        SoftButton(
          icon: TablerIcons.link,
          label: l10n.trackLink,
          height: 36,
          radius: 18,
          fontSize: 12.5,
          onTap: () => tools.linkTrack(fileTypeLabel: l10n.trackAudioFileType),
        ),
      ],
    ),
  );

  Widget _player(AppLocalizations l10n, AudioTrack t) {
    final seconds = t.length.inMilliseconds / 1000;
    final number = NumberFormat.decimalPattern(l10n.localeName);
    final sign = t.pitch > 0 ? '+' : (t.pitch < 0 ? '−' : '');
    final pitch = l10n.trackPitchValue('$sign${number.format(t.pitch.abs())}');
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
              l10n.trackTime(
                formatDuration(t.position),
                formatDuration(t.length),
              ),
              style: EncoreText.sans(
                size: 12,
                weight: FontWeight.w500,
                color: t.playing ? EncoreColors.amber : EncoreColors.white(0.6),
              ),
            ),
          ],
        ),
        // Media time and transport controls aren't mirrored in RTL.
        Directionality(
          textDirection: TextDirection.ltr,
          child: SliderTheme(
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
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.ltr,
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
                label: l10n.trackSpeed,
                value: l10n.trackSpeedValue(
                  NumberFormat('0.00', l10n.localeName).format(t.speed),
                ),
                highlight: (t.speed - 1).abs() > 0.001,
                onStep: (d) => t.setSpeed(t.speed + d * AudioTrack.speedStep),
              ),
            ),
            Expanded(
              child: TrackStepper(
                label: l10n.trackPitch,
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
          title: l10n.trackKeepPlaying,
          detail: l10n.trackKeepPlayingDetail,
          value: t.keepPlayingAcrossScores,
          onTap: () => t.setKeepPlaying(!t.keepPlayingAcrossScores),
        ),
      ],
    );
  }
}
