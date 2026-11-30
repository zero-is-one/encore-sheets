import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'practice_tools.dart';

/// Tuner: the heard note, how many cents sharp or flat on a −50…+50 scale,
/// and the reference pitch (A = 440 Hz by default). The reading is fixed
/// until the microphone is wired up.
class TunerPanel extends StatelessWidget {
  const TunerPanel({required this.tools, super.key});

  final PracticeTools tools;

  @override
  Widget build(BuildContext context) {
    final t = tools;
    final cents = t.heardCents;
    final inTune = cents.abs() <= 5;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t.heardNote, style: EncoreText.serif(size: 56, height: 1)),
        const SizedBox(height: 4),
        Text(
          '${cents >= 0 ? '+' : ''}$cents cents · ${inTune
              ? 'in tune'
              : cents > 0
              ? 'sharp'
              : 'flat'}',
          style: EncoreText.sans(
            size: 12,
            color: inTune ? EncoreColors.emerald : EncoreColors.amber,
          ),
        ),
        const SizedBox(height: 14),
        _Scale(cents: cents),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Reference  A = ${t.referencePitch} Hz',
                style: EncoreText.sans(
                  size: 12.5,
                  color: EncoreColors.white(0.7),
                ),
              ),
            ),
            for (final (icon, delta) in [
              (TablerIcons.minus, -1),
              (TablerIcons.plus, 1),
            ])
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: RoundIconButton(
                  icon: icon,
                  size: 32,
                  background: EncoreColors.white(0.08),
                  onTap: () => t.setReferencePitch(t.referencePitch + delta),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// −50…+50 cent scale with a marker for [cents] and a green center zone.
class _Scale extends StatelessWidget {
  const _Scale({required this.cents});

  final int cents;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final x = w / 2 + (cents.clamp(-50, 50) / 50) * (w / 2);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 11,
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: EncoreColors.white(0.08),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Positioned(
                left: w / 2 - w * 0.05,
                width: w * 0.1,
                top: 11,
                child: Container(
                  height: 6,
                  color: EncoreColors.emerald.withValues(alpha: 0.5),
                ),
              ),
              Positioned(
                left: x - 1.5,
                top: 0,
                child: Container(
                  width: 3,
                  height: 28,
                  decoration: BoxDecoration(
                    color: EncoreColors.amber,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
