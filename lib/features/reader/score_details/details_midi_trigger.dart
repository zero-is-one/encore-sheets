import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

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
    return Row(
      children: [
        SizedBox(
          width: 22,
          child: AppIcon(
            TablerIcons.antenna,
            size: 13,
            color: learning ? EncoreColors.amber : EncoreColors.white(0.55),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                learning
                    ? 'Waiting for a MIDI message…'
                    : t?.triggerLabel ?? 'Not set',
                style: EncoreText.sans(
                  size: 13.5,
                  color: learning
                      ? EncoreColors.amber
                      : t == null
                      ? EncoreColors.white(0.4)
                      : Colors.white,
                ),
              ),
              if (!learning && t != null)
                Text(
                  t.hex,
                  style: EncoreText.sans(
                    size: 11.5,
                    color: EncoreColors.white(0.45),
                  ),
                ),
            ],
          ),
        ),
        if (t != null && !learning)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: RoundIconButton(
              icon: TablerIcons.x,
              size: 30,
              iconSize: 11,
              background: EncoreColors.white(0.07),
              onTap: onClear,
            ),
          ),
        SoftButton(
          icon: learning ? TablerIcons.x : TablerIcons.ear,
          label: learning ? 'Cancel' : 'Learn',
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
