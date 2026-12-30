import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'practice_tools.dart';

/// The Practice popover's tools along its top, on a phone held upright, with
/// the open tool's [pin] at the end. It takes the place of the rail and of
/// the heading, so the tool gets the full width.
class PracticeToolStrip extends StatelessWidget {
  const PracticeToolStrip({required this.tools, required this.pin, super.key});

  final PracticeTools tools;
  final Widget pin;

  /// How much higher it is than the heading it replaces: what the open tool
  /// has less, where it works out its height from the screen's.
  static double extraIn(BuildContext context) =>
      PhoneScreen.upright(context) ? 19 : 0;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.only(bottom: 8),
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.divider)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final tool in PracticeTool.values)
                PracticeToolButton(
                  tool: tool,
                  selected: tool == tools.selected,
                  running: tools.isRunning(tool),
                  onTap: () => tools.select(tool),
                  named: true,
                ),
            ],
          ),
        ),
        Container(
          width: 1,
          height: 24,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          color: EncoreColors.divider,
        ),
        pin,
      ],
    ),
  );
}

/// One tool in the popover's rail or strip: amber when selected, with an amber dot while it
/// runs in the background.
class PracticeToolButton extends StatelessWidget {
  const PracticeToolButton({
    required this.tool,
    required this.selected,
    required this.running,
    required this.onTap,
    this.named = false,
    super.key,
  });

  final PracticeTool tool;
  final bool selected;
  final bool running;
  final VoidCallback onTap;

  /// Says its name itself, where no heading does.
  final bool named;

  @override
  Widget build(BuildContext context) {
    const amber = EncoreColors.amber;
    return SizedBox.square(
      dimension: 40,
      child: Stack(
        children: [
          Positioned.fill(
            child: Tap(
              onTap: onTap,
              tooltip: named ? tool.label(context.l10n) : null,
              selected: named ? selected : null,
              radius: 10,
              color: selected
                  ? amber.withValues(alpha: 0.16)
                  : Colors.transparent,
              child: Center(
                child: AppIcon(
                  tool.icon,
                  size: 16,
                  color: selected ? amber : EncoreColors.textSecondary,
                ),
              ),
            ),
          ),
          if (running && !selected)
            const PositionedDirectional(
              top: 5,
              end: 5,
              child: SizedBox.square(
                dimension: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: amber,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
