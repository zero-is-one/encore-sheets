import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'practice_tools.dart';

/// "Speed" over − 0.85× +: a compact stepper for the track panel.
class TrackStepper extends StatelessWidget {
  const TrackStepper({
    required this.label,
    required this.value,
    required this.onStep,
    this.highlight = false,
    super.key,
  });

  final String label;
  final String value;

  /// Away from the default (shown amber).
  final bool highlight;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    Widget step(IconData icon, int d) => RoundIconButton(
      icon: icon,
      size: 28,
      iconSize: 10,
      background: EncoreColors.white(0.08),
      onTap: () => onStep(d),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: EncoreText.sans(size: 11, color: EncoreColors.white(0.5)),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            step(TablerIcons.minus, -1),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.center,
                maxLines: 1,
                style: EncoreText.sans(
                  size: 13.5,
                  weight: FontWeight.w600,
                  color: highlight ? EncoreColors.amber : Colors.white,
                ),
              ),
            ),
            step(TablerIcons.plus, 1),
          ],
        ),
      ],
    );
  }
}

/// Small pill chip ("A 0:48", "Clear", "p.2 0:48").
class TrackChip extends StatelessWidget {
  const TrackChip({
    required this.label,
    required this.onTap,
    this.on = false,
    this.onRemove,
    super.key,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final fg = on ? EncoreColors.amber : EncoreColors.white(0.75);
    return Tap(
      onTap: onTap,
      radius: 14,
      color: on
          ? EncoreColors.amber.withValues(alpha: 0.16)
          : EncoreColors.white(0.06),
      child: Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          10,
          6,
          onRemove == null ? 10 : 6,
          6,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: EncoreText.sans(
                size: 12,
                weight: FontWeight.w500,
                color: fg,
              ),
            ),
            if (onRemove case final remove?) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: remove,
                child: AppIcon(TablerIcons.x, size: 10, color: fg),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A–B loop: set A, set B (each showing its time once set) and Clear.
class TrackLoopChips extends StatelessWidget {
  const TrackLoopChips({required this.track, super.key});

  final AudioTrack track;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = track;
    return Row(
      spacing: 4,
      children: [
        SizedBox(
          width: 22,
          child: AppIcon(
            TablerIcons.repeat,
            size: 13,
            color: t.looping ? EncoreColors.amber : EncoreColors.white(0.65),
          ),
        ),
        const SizedBox(width: 4),
        TrackChip(
          label: t.loopA == null
              ? l10n.trackSetA
              : l10n.trackLoopA(formatDuration(t.loopA!)),
          on: t.loopA != null,
          onTap: t.setLoopA,
        ),
        TrackChip(
          label: t.loopB == null
              ? l10n.trackSetB
              : l10n.trackLoopB(formatDuration(t.loopB!)),
          on: t.loopB != null,
          onTap: t.setLoopB,
        ),
        if (t.loopA != null || t.loopB != null)
          TrackChip(label: l10n.commonClear, onTap: t.clearLoop),
      ],
    );
  }
}

/// "Record page cues" switch row, an amber dot while recording, with the
/// cues beneath (tap one to jump there).
class TrackCues extends StatelessWidget {
  const TrackCues({required this.track, super.key});

  final AudioTrack track;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = track;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrackSetting(
          icon: TablerIcons.file_music,
          title: l10n.trackRecordCues,
          detail: t.recordingCues
              ? l10n.trackRecordCuesActive
              : l10n.trackCueCount(t.cues.length),
          value: t.recordingCues,
          onTap: t.toggleRecordingCues,
          badge: t.recordingCues
              ? const SizedBox.square(
                  dimension: 7,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: EncoreColors.amber,
                      shape: BoxShape.circle,
                    ),
                  ),
                )
              : null,
        ),
        if (t.cues.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 30, bottom: 8),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final c in t.cues)
                  TrackChip(
                    label: l10n.trackCueChip(c.page, formatDuration(c.at)),
                    onTap: () => t.seek(c.at),
                    onRemove: t.recordingCues
                        ? () => t.removeCue(c.page)
                        : null,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A labelled switch row in the metronome's style, with an optional
/// [badge] after the title.
class TrackSetting extends StatelessWidget {
  const TrackSetting({
    required this.icon,
    required this.title,
    required this.detail,
    required this.value,
    required this.onTap,
    this.badge,
    super.key,
  });

  final IconData icon;
  final String title;
  final String detail;
  final bool value;
  final VoidCallback onTap;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: EncoreColors.white(0.07))),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: AppIcon(icon, size: 13, color: EncoreColors.white(0.65)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: 13.5,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                    ?badge,
                  ],
                ),
                Text(
                  detail,
                  style: EncoreText.sans(
                    size: 11,
                    color: EncoreColors.white(0.5),
                  ),
                ),
              ],
            ),
          ),
          EncoreSwitch(value: value, onTap: onTap),
        ],
      ),
    );
  }
}
