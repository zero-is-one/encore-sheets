import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Tap-zone hints shown with the controls: chevrons at the page edges.
/// The gestures themselves are taught once, by the gesture guide.
class ZoneHints extends StatelessWidget {
  const ZoneHints({required this.visible, super.key});

  final bool visible;

  @override
  Widget build(BuildContext context) {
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
