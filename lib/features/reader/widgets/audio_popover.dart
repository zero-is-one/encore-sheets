import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Metronome card and quick audio tools.
class AudioPopover extends StatelessWidget {
  const AudioPopover({super.key});

  @override
  Widget build(BuildContext context) {
    Widget tool(FaIconData icon, String label, {Color? color}) => Expanded(
      child: SizedBox(
        height: 64,
        child: Tap(
          onTap: () {},
          color: EncoreColors.white(0.06),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Fa(icon, size: 15, color: color ?? EncoreColors.white(0.75)),
              const SizedBox(height: 6),
              Text(
                label,
                style: EncoreText.sans(
                  size: 11,
                  color: EncoreColors.white(0.75),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    Widget step(FaIconData icon) => RoundIconButton(
      icon: icon,
      size: 36,
      background: EncoreColors.white(0.08),
      onTap: () {},
    );

    return FrostedPanel(
      width: 300,
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EncoreColors.white(0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Fa(
                      FontAwesomeIcons.stopwatch,
                      size: 11,
                      color: EncoreColors.white(0.6),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Metronome',
                        style: EncoreText.sans(
                          size: 12,
                          color: EncoreColors.white(0.6),
                        ),
                      ),
                    ),
                    Text(
                      '3/4',
                      style: EncoreText.sans(
                        size: 11,
                        color: EncoreColors.white(0.45),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    step(FontAwesomeIcons.minus),
                    Column(
                      children: [
                        Text(
                          '108',
                          style: EncoreText.sans(
                            size: 30,
                            weight: FontWeight.w600,
                            height: 1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'BPM · Moderato',
                          style: EncoreText.sans(
                            size: 10,
                            color: EncoreColors.white(0.45),
                          ),
                        ),
                      ],
                    ),
                    step(FontAwesomeIcons.plus),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 8,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: EncoreColors.white(0.2),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                AmberButton(
                  icon: FontAwesomeIcons.play,
                  label: 'Start',
                  height: 40,
                  radius: 12,
                  fontSize: 13,
                  expand: true,
                  onTap: () {},
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            spacing: 8,
            children: [
              tool(FontAwesomeIcons.towerBroadcast, 'Tuner'),
              tool(
                FontAwesomeIcons.solidCircle,
                'Record',
                color: EncoreColors.rose,
              ),
              tool(FontAwesomeIcons.solidHeadphones, 'Track'),
            ],
          ),
        ],
      ),
    );
  }
}
