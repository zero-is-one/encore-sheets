import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/midi/midi_message.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Small caps heading over a group in the MIDI pane.
class MidiHeading extends StatelessWidget {
  const MidiHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 8),
      child: Text(text.toUpperCase(), style: EncoreText.label()),
    );
  }
}

/// Pill chip: a device, a preset or a saved preset, amber when [on], with
/// an optional muted [detail] (the preset's hex).
class MidiChip extends StatelessWidget {
  const MidiChip({
    required this.label,
    required this.onTap,
    this.icon,
    this.detail,
    this.on = false,
    super.key,
  });

  final String label;
  final IconData? icon;
  final String? detail;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = on ? EncoreColors.amber : EncoreColors.textPrimary;
    return Tap(
      onTap: onTap,
      radius: 16,
      color: on
          ? EncoreColors.amber.withValues(alpha: 0.16)
          : EncoreColors.fill,
      border: Border.all(
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.4)
            : EncoreColors.divider,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            if (icon case final i?) AppIcon(i, size: 12, color: fg),
            Text(
              label,
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w500,
                color: fg,
              ),
            ),
            if (detail case final d?)
              Text(
                d,
                style: EncoreText.sans(
                  size: TextSize.caption,
                  color: EncoreColors.textMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One message sent when the score opens: label, hex and remove.
class MidiMessageRow extends StatelessWidget {
  const MidiMessageRow({
    required this.message,
    required this.onRemove,
    super.key,
  });

  final MidiMessage message;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: EncoreColors.divider)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: AppIcon(
              TablerIcons.send,
              size: 13,
              color: EncoreColors.textTertiary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message.label(context.l10n),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: TextSize.callout),
            ),
          ),
          Text(
            message.hex,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textMuted,
            ),
          ),
          const SizedBox(width: 10),
          RoundIconButton(
            icon: TablerIcons.x,
            tooltip: context.l10n.commonRemove,
            size: 30,
            iconSize: 11,
            background: EncoreColors.fillRaised,
            onTap: onRemove,
          ),
        ],
      ),
    );
  }
}
