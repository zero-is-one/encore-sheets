import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';

/// Paper tones as labelled swatches; the chosen one is ringed in amber.
class PaperPicker extends StatelessWidget {
  const PaperPicker({required this.paper, required this.onPaper, super.key});

  final Paper paper;
  final ValueChanged<Paper> onPaper;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 10,
      children: [
        for (final p in Paper.values) _swatch(p),
      ],
    );
  }

  Widget _swatch(Paper p) {
    final name = '${p.name[0].toUpperCase()}${p.name.substring(1)}';
    final on = p == paper;
    return Semantics(
      button: true,
      selected: on,
      label: '$name paper',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => onPaper(p),
        behavior: HitTestBehavior.opaque,
        child: Column(
          spacing: 6,
          children: [
            Tap(
              onTap: () => onPaper(p),
              radius: 10,
              border: Border.all(
                color: on ? EncoreColors.amber : EncoreColors.white(0.12),
                width: 2,
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Container(
                  width: 44,
                  height: 30,
                  decoration: BoxDecoration(
                    color: p.color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Center(
                    child: Text(
                      '♩',
                      style: EncoreText.serif(
                        size: 15,
                        color: p == Paper.night
                            ? const Color(0xFFE5E5E5)
                            : const Color(0xFF262626),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Text(
              name,
              style: EncoreText.sans(
                size: 12,
                color: on ? EncoreColors.amber : EncoreColors.white(0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Remember for this score" with a switch, at the foot of the Display
/// card: the pin lights amber when on.
class RememberRow extends StatelessWidget {
  const RememberRow({required this.on, required this.onTap, super.key});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            AppIcon(
              on ? TablerIcons.pinned : TablerIcons.pin,
              size: 16,
              color: on ? EncoreColors.amber : EncoreColors.white(0.5),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Remember for this score',
                    style: EncoreText.sans(size: 14, weight: FontWeight.w500),
                  ),
                  Text(
                    'Opens this way next time',
                    style: EncoreText.sans(
                      size: 11.5,
                      color: EncoreColors.white(0.45),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            EncoreSwitch(value: on, onTap: onTap),
          ],
        ),
      ),
    );
  }
}
