import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Tap-zone hints shown with the controls: chevrons at the edges and a
/// gesture cheat-sheet pill above the seek bar.
class ZoneHints extends StatelessWidget {
  const ZoneHints({required this.visible, super.key});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 640;
    Widget chevron(IconData icon) => Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.7),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: AppIcon(icon, size: 13, color: EncoreColors.white(0.9)),
      ),
    );
    final dot = Container(
      width: 4,
      height: 4,
      decoration: BoxDecoration(
        color: EncoreColors.white(0.3),
        shape: BoxShape.circle,
      ),
    );
    final hint = EncoreText.sans(size: 11, color: EncoreColors.white(0.8));
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        child: Stack(
          children: [
            Positioned(
              left: 12,
              top: 0,
              bottom: 0,
              child: Center(child: chevron(TablerIcons.chevron_left)),
            ),
            Positioned(
              right: 12,
              top: 0,
              bottom: 0,
              child: Center(child: chevron(TablerIcons.chevron_right)),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 92 + MediaQuery.paddingOf(context).bottom,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: EncoreColors.ink.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(color: Color(0x40000000), blurRadius: 12),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const AppIcon(
                            TablerIcons.hand_finger,
                            size: 11,
                            color: EncoreColors.amber,
                          ),
                          const SizedBox(width: 6),
                          Text('Tap center to hide', style: hint),
                        ],
                      ),
                      dot,
                      if (wide) ...[
                        Text('Double-tap for display', style: hint),
                        dot,
                      ],
                      Text('Hold to annotate', style: hint),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "2 / 4" pill flashed in the corner when turning pages with controls hidden.
class PagePill extends StatelessWidget {
  const PagePill({required this.label, required this.visible, super.key});

  final String label;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 300),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            label,
            style: EncoreText.sans(size: 12, weight: FontWeight.w500),
          ),
        ),
      ),
    );
  }
}

/// Amber inset frame around the screen while annotating.
class AnnotationFrame extends StatelessWidget {
  const AnnotationFrame({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(
          color: EncoreColors.amber.withValues(alpha: 0.7),
          width: 4,
        ),
      ),
    ),
  );
}
