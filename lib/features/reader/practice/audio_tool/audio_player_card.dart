import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../practice_tools.dart';
import 'pop_out.dart';

/// The loaded track or take: previous / next, its name, a progress bar
/// you can drag (the loop shown under it), and skip back (to the loop's
/// start while looping), −10 s, play, +10 s and loop on/off. Space plays
/// and pauses while it has focus.
class AudioPlayerCard extends StatelessWidget {
  const AudioPlayerCard({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final a = tools.audio;
    final t = tools.track;
    final all = a.sources;
    final cur = a.current;
    final index = all.indexWhere((s) => s.key == a.currentKey);
    final kind = cur?.take != null ? l10n.audioKindTake : l10n.audioKindTrack;
    final seconds = t.length.inMilliseconds / 1000;
    Widget arrow(IconData icon, int d, String tip) => Tooltip(
      message: tip,
      child: SizedBox(
        width: 36,
        height: 44,
        child: Tap(
          onTap: all.length > 1 ? () => a.step(d) : null,
          radius: 8,
          child: Center(
            child: AppIcon(
              icon,
              size: 15,
              directional: true,
              color: all.length > 1
                  ? EncoreColors.textSecondary
                  : EncoreColors.disabledText,
            ),
          ),
        ),
      ),
    );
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
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
        decoration: BoxDecoration(
          color: EncoreColors.fillFaint,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                arrow(TablerIcons.chevron_left, -1, l10n.audioPrevious),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        l10n.audioSourcePosition(kind, index + 1, all.length),
                        style: EncoreText.sans(
                          size: TextSize.caption,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.name ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: EncoreText.serif(
                          size: TextSize.headline,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
                arrow(TablerIcons.chevron_right, 1, l10n.audioNext),
              ],
            ),
            // Media time and transport controls aren't mirrored in RTL.
            Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AudioSlider(
                    value: t.position.inMilliseconds / 1000,
                    max: seconds,
                    onChanged: (v) =>
                        t.seek(Duration(milliseconds: (v * 1000).round())),
                  ),
                  _LoopBand(track: t),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          formatDuration(t.position),
                          style: _time(t.playing),
                        ),
                        Text(
                          l10n.audioRemaining(
                            formatDuration(t.length - t.position),
                          ),
                          style: _time(false),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _Transport(tools: tools),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static TextStyle _time(bool playing) => EncoreText.sans(
    size: TextSize.caption,
    weight: FontWeight.w500,
    color: playing ? EncoreColors.amber : EncoreColors.textTertiary,
  );
}

/// The loop's stretch, lined up under the progress bar.
class _LoopBand extends StatelessWidget {
  const _LoopBand({required this.track});

  final AudioTrack track;

  @override
  Widget build(BuildContext context) {
    final t = track;
    final total = t.length.inMilliseconds;
    if (!t.hasLoopPoints || total <= 0) return const SizedBox(height: 4);
    final a = t.loopA!.inMilliseconds / total;
    final b = t.loopB!.inMilliseconds / total;
    return Padding(
      // The slider's track is inset by its overlay.
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        height: 4,
        child: LayoutBuilder(
          builder: (context, c) => Stack(
            children: [
              Positioned(
                left: c.maxWidth * a,
                width: (c.maxWidth * (b - a)).clamp(2, c.maxWidth),
                top: 0,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: EncoreColors.amber.withValues(
                      alpha: t.loopOn ? 0.7 : 0.25,
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
      VoidCallback onTap, {
      bool on = false,
    }) => RoundIconButton(
      tooltip: tip,
      icon: icon,
      size: 40,
      iconSize: 15,
      background: on
          ? EncoreColors.amber.withValues(alpha: 0.18)
          : EncoreColors.fillRaised,
      foreground: on ? EncoreColors.amber : Colors.white,
      onTap: onTap,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 12,
      children: [
        small(
          TablerIcons.player_skip_back_filled,
          t.looping ? l10n.audioBackToLoopStart : l10n.audioBackToStart,
          t.skipBack,
        ),
        small(
          TablerIcons.rewind_backward_10,
          l10n.audioBack10,
          () => t.skip(-AudioTrack.skipBy),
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
        small(
          TablerIcons.rewind_forward_10,
          l10n.audioForward10,
          () => t.skip(AudioTrack.skipBy),
        ),
        small(
          TablerIcons.repeat,
          l10n.audioLoopToggle,
          () => t.setLoopOn(!t.loopOn),
          on: t.loopOn && t.hasLoopPoints,
        ),
      ],
    );
  }
}
