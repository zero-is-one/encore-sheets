import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';

/// A title (and optional subtitle) with a switch, for the Display card.
class DisplaySwitchRow extends StatelessWidget {
  const DisplaySwitchRow({
    required this.title,
    required this.value,
    required this.onTap,
    this.subtitle,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: EncoreText.sans(size: 14)),
                  if (subtitle case final s?)
                    Text(
                      s,
                      style: EncoreText.sans(
                        size: 11.5,
                        color: EncoreColors.white(0.45),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            EncoreSwitch(value: value, onTap: onTap),
          ],
        ),
      ),
    );
  }
}

/// Paper tones as swatches; the chosen one is ringed in amber.
class PaperPicker extends StatelessWidget {
  const PaperPicker({required this.paper, required this.onPaper, super.key});

  final Paper paper;
  final ValueChanged<Paper> onPaper;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 8,
      children: [
        for (final p in Paper.values)
          Expanded(
            child: Tap(
              onTap: () => onPaper(p),
              color: EncoreColors.white(0.06),
              border: p == paper
                  ? Border.all(color: EncoreColors.amber, width: 2)
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: p.color,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(
                        child: Text(
                          '♩',
                          style: EncoreText.serif(
                            size: 18,
                            color: p == Paper.night
                                ? const Color(0xFFE5E5E5)
                                : const Color(0xFF262626),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${p.name[0].toUpperCase()}${p.name.substring(1)}',
                      style: EncoreText.sans(size: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The Display card's Automatic scrolling section: speed (seconds per
/// screen), "Continue to next setlist piece", and Start / Stop.
class AutoscrollSection extends StatelessWidget {
  const AutoscrollSection({
    required this.options,
    required this.onChanged,
    required this.onToggle,
    super.key,
  });

  final DisplayOptions options;
  final VoidCallback onChanged;

  /// Starts or stops scrolling (and closes the card when starting).
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final o = options;
    final muted = EncoreText.sans(size: 12, color: EncoreColors.white(0.6));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 4),
          child: Text('Automatic scrolling', style: muted),
        ),
        Row(
          children: [
            Text('Speed', style: EncoreText.sans(size: 14)),
            Expanded(
              child: SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: EncoreColors.amber,
                  thumbColor: EncoreColors.amber,
                  inactiveTrackColor: EncoreColors.white(0.15),
                  overlayShape: SliderComponentShape.noOverlay,
                ),
                child: Slider(
                  // Left is slow (60 s a screen), right is fast (5 s).
                  value: (65 - o.scrollSeconds).toDouble(),
                  min: 5,
                  max: 60,
                  divisions: 55,
                  onChanged: (v) {
                    o.scrollSeconds = 65 - v.round();
                    onChanged();
                  },
                ),
              ),
            ),
            SizedBox(
              width: 76,
              child: Text(
                '${o.scrollSeconds} s / screen',
                textAlign: TextAlign.end,
                style: muted,
              ),
            ),
          ],
        ),
        DisplaySwitchRow(
          title: 'Continue to next setlist piece',
          value: o.scrollNext,
          onTap: () {
            o.scrollNext = !o.scrollNext;
            onChanged();
          },
        ),
        const SizedBox(height: 6),
        SoftButton(
          icon: o.scrolling ? TablerIcons.player_stop : TablerIcons.player_play,
          label: o.scrolling ? 'Stop scrolling' : 'Start scrolling',
          height: 40,
          radius: 12,
          onTap: onToggle,
        ),
      ],
    );
  }
}
