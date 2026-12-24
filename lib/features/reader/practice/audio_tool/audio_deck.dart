import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../practice_tools.dart';
import 'audio_bar.dart';
import 'audio_setting_pop_outs.dart';
import 'pop_out.dart';
import 'step_box.dart';

/// The player, on both pages of the Audio tool: its [bar], the times, skip
/// back, play, skip to the next audio (when they follow each other) and
/// loop, with the page's own settings ([children]) under them. Space plays
/// and pauses while it has focus.
class AudioDeck extends StatelessWidget {
  const AudioDeck({
    required this.tools,
    required this.bar,
    required this.children,
    super.key,
  });

  final PracticeTools tools;
  final AudioBar bar;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Focus(
    autofocus: true,
    onKeyEvent: (node, event) {
      if (event is KeyDownEvent &&
          event.logicalKey == LogicalKeyboardKey.space) {
        tools.toggleTrack();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    },
    child: Container(
      padding: const EdgeInsets.fromLTRB(8, 11, 8, 8),
      decoration: BoxDecoration(
        color: EncoreColors.fillFaint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          bar,
          const SizedBox(height: 6),
          // Media times and transport controls aren't mirrored in RTL.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                _times(context.l10n),
                const SizedBox(height: 6),
                _Transport(tools: tools),
              ],
            ),
          ),
          for (final c in children) ...[const SizedBox(height: 8), c],
        ],
      ),
    ),
  );

  Widget _times(AppLocalizations l10n) {
    final t = tools.track;
    Widget time(Duration d, {required bool lit}) => Text(
      formatDuration(d),
      style: EncoreText.sans(
        size: TextSize.caption,
        weight: FontWeight.w500,
        color: lit ? EncoreColors.amber : EncoreColors.textTertiary,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          time(t.position, lit: t.playing),
          Expanded(
            child: Text(
              _says(l10n, t),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.caption,
                weight: FontWeight.w600,
                color: EncoreColors.amber,
              ),
            ),
          ),
          time(t.length, lit: false),
        ],
      ),
    );
  }

  /// What the player is at, beyond playing.
  static String _says(AppLocalizations l10n, AudioTrack t) {
    if (t.restLeft > Duration.zero) {
      return l10n.audioResting((t.restLeft.inMilliseconds / 1000).ceil());
    }
    if (t.looping) {
      return t.ramp > 0 && t.speed < 1
          ? l10n.audioLoopRound(t.times, (t.heardSpeed * 100).round())
          : l10n.audioLooping;
    }
    return t.steps.length > 1
        ? l10n.audioCount(t.index + 1, t.steps.length)
        : '';
  }
}

class _Transport extends StatelessWidget {
  const _Transport({required this.tools});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = tools.track;
    Widget small(
      IconData icon,
      String tip,
      VoidCallback? onTap, {
      bool lit = false,
    }) => RoundIconButton(
      tooltip: tip,
      icon: icon,
      size: 40,
      iconSize: 15,
      background: lit
          ? EncoreColors.amber.withValues(alpha: 0.18)
          : EncoreColors.fillRaised,
      foreground: lit
          ? EncoreColors.amber
          : onTap == null
          ? EncoreColors.disabledText
          : Colors.white,
      onTap: onTap,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 14,
      children: [
        small(
          TablerIcons.player_skip_back_filled,
          t.looping ? l10n.audioBackToLoopStart : l10n.audioBackToStart,
          t.skipBack,
        ),
        RoundIconButton(
          tooltip: l10n.audioPlayPause,
          icon: t.playing
              ? TablerIcons.player_pause_filled
              : TablerIcons.player_play_filled,
          size: 52,
          iconSize: 19,
          background: EncoreColors.amber,
          foreground: EncoreColors.ink,
          onTap: tools.toggleTrack,
        ),
        if (t.steps.length > 1)
          small(
            TablerIcons.player_skip_forward_filled,
            l10n.audioSkipNext,
            t.index + 1 < t.steps.length ? t.skipNext : null,
          ),
        small(
          TablerIcons.repeat,
          t.hasLoopPoints ? l10n.audioLoopToggle : l10n.audioLoopTen,
          t.tapLoop,
          lit: t.looping,
        ),
      ],
    );
  }
}

/// The speed, 5% at a time. Tapping it opens the finer settings.
class SpeedBox extends StatelessWidget {
  const SpeedBox({required this.track, super.key});

  final AudioTrack track;

  @override
  Widget build(BuildContext context) => PopOut(
    listenable: track,
    opener: (open, toggle) => StepBox(
      label: context.l10n.audioSpeed,
      value: context.l10n.audioPercent(speedPercent(track.speed)),
      highlight: track.speed != 1,
      open: open,
      onStep: (d) => track.setSpeed(track.speed + d * AudioTrack.speedStep),
      onValue: toggle,
    ),
    builder: (_, close) => PitchSpeedPopOut(track: track, close: close),
  );
}

/// The pitch, a half step at a time. Tapping it opens the finer settings.
class PitchBox extends StatelessWidget {
  const PitchBox({required this.track, super.key});

  final AudioTrack track;

  @override
  Widget build(BuildContext context) => PopOut(
    listenable: track,
    end: true,
    opener: (open, toggle) => StepBox(
      label: context.l10n.audioPitch,
      value: signed(track.pitch),
      highlight: track.pitch != 0 || track.cents != 0,
      open: open,
      onStep: (d) => track.setPitch(track.pitch + d),
      onValue: toggle,
    ),
    builder: (_, close) => PitchSpeedPopOut(track: track, close: close),
  );
}

/// Opens While playing: staying on the score, and turning its pages.
class WhilePlayingButton extends StatelessWidget {
  const WhilePlayingButton({required this.track, super.key});

  final AudioTrack track;

  @override
  Widget build(BuildContext context) => PopOut(
    listenable: track,
    end: true,
    opener: (open, toggle) => SizedBox(
      width: 36,
      height: StepBox.height,
      child: Tap(
        onTap: toggle,
        tooltip: context.l10n.audioWhilePlaying,
        radius: 10,
        color: open
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.fill,
        child: Center(
          child: AppIcon(
            TablerIcons.settings,
            size: 15,
            color: open ? EncoreColors.amber : EncoreColors.textSecondary,
          ),
        ),
      ),
    ),
    builder: (_, close) => WhilePlayingPopOut(track: track, close: close),
  );
}
