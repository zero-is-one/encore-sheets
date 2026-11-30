import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'practice_tools.dart';

/// Metronome: tempo with − / +, beats per bar, a dot per beat (the current
/// one lit while playing) and Start / Stop.
class MetronomePanel extends StatelessWidget {
  const MetronomePanel({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final t = tools;
    Widget step(IconData icon, int delta) => RoundIconButton(
      icon: icon,
      size: 40,
      background: EncoreColors.white(0.08),
      onTap: () => t.setBpm(t.bpm + delta),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            step(TablerIcons.minus, -1),
            Column(
              children: [
                Text(
                  '${t.bpm}',
                  style: EncoreText.sans(
                    size: 40,
                    weight: FontWeight.w600,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'BPM · ${t.tempoName}',
                  style: EncoreText.sans(
                    size: 11,
                    color: EncoreColors.white(0.5),
                  ),
                ),
              ],
            ),
            step(TablerIcons.plus, 1),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            for (var i = 0; i < t.beatsPerBar; i++)
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.ticking && i == t.beat
                      ? EncoreColors.amber
                      : EncoreColors.white(0.2),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        _MeterPicker(value: t.beatsPerBar, onChanged: t.setBeatsPerBar),
        const SizedBox(height: 12),
        AmberButton(
          icon: t.ticking ? TablerIcons.player_stop : TablerIcons.player_play,
          label: t.ticking ? 'Stop' : 'Start',
          height: 44,
          radius: 12,
          fontSize: 13.5,
          expand: true,
          onTap: t.toggleMetronome,
        ),
      ],
    );
  }
}

/// Beats per bar: 2/4, 3/4, 4/4, 6/8.
class _MeterPicker extends StatelessWidget {
  const _MeterPicker({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  static const _options = [(2, '2/4'), (3, '3/4'), (4, '4/4'), (6, '6/8')];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        spacing: 3,
        children: [
          for (final (beats, label) in _options)
            Expanded(
              child: SizedBox(
                height: 32,
                child: Tap(
                  onTap: () => onChanged(beats),
                  radius: 8,
                  color: beats == value ? Colors.white : Colors.transparent,
                  child: Center(
                    child: Text(
                      label,
                      style: EncoreText.sans(
                        size: 12.5,
                        weight: FontWeight.w500,
                        color: beats == value
                            ? EncoreColors.ink
                            : EncoreColors.white(0.75),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
