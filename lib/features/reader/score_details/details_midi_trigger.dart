import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/midi/midi_message.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The learned message that opens a score: its name and hex, clear, and
/// Learn (Cancel while waiting for a press).
class MidiTriggerRow extends StatelessWidget {
  const MidiTriggerRow({
    required this.trigger,
    required this.learning,
    required this.onLearn,
    required this.onClear,
    super.key,
  });

  final MidiMessage? trigger;
  final bool learning;
  final VoidCallback onLearn;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = trigger;
    final l10n = context.l10n;
    return Row(
      children: [
        SizedBox(
          width: 22,
          child: AppIcon(
            TablerIcons.antenna,
            size: 13,
            color: learning ? EncoreColors.amber : EncoreColors.textTertiary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                learning
                    ? l10n.detailsMidiWaiting
                    : t?.triggerLabel(l10n) ?? l10n.detailsMidiNotSet,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: learning
                      ? EncoreColors.amber
                      : t == null
                      ? EncoreColors.textMuted
                      : Colors.white,
                ),
              ),
              if (!learning && t != null)
                Text(
                  t.hex,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
            ],
          ),
        ),
        if (t != null && !learning)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: RoundIconButton(
              icon: TablerIcons.x,
              tooltip: context.l10n.commonClear,
              size: 30,
              iconSize: 11,
              background: EncoreColors.fillRaised,
              onTap: onClear,
            ),
          ),
        SoftButton(
          icon: learning ? TablerIcons.x : TablerIcons.ear,
          label: learning ? l10n.commonCancel : l10n.detailsMidiLearn,
          height: 34,
          radius: 17,
          fontSize: 12.5,
          horizontal: 14,
          active: learning,
          onTap: onLearn,
        ),
      ],
    );
  }
}
