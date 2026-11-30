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

/// The corner pills: the setlist [piece] ("3 of 5 · Gymnopédie No. 1",
/// flashed on arriving in it) beside the [page] pill ("1 / 3", flashed on
/// page turns). A null pill isn't drawn.
class TurnPills extends StatelessWidget {
  const TurnPills({
    required this.piece,
    required this.page,
    required this.showPiece,
    required this.showPage,
    super.key,
  });

  final ({String lead, String title})? piece;
  final String? page;
  final bool showPiece;
  final bool showPage;

  @override
  Widget build(BuildContext context) {
    final p = piece;
    final pageLabel = page;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        if (p != null)
          PagePill(lead: p.lead, label: p.title, visible: showPiece),
        if (pageLabel != null) PagePill(label: pageLabel, visible: showPage),
      ],
    );
  }
}

/// "2 / 4" pill flashed in the corner when turning pages with controls
/// hidden. With a [lead] ("3 of 5", in amber) it names a setlist piece.
class PagePill extends StatelessWidget {
  const PagePill({
    required this.label,
    required this.visible,
    this.lead,
    super.key,
  });

  final String label;
  final bool visible;
  final String? lead;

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
          child: Text.rich(
            TextSpan(
              children: [
                if (lead != null)
                  TextSpan(
                    text: '$lead  ·  ',
                    style: EncoreText.sans(
                      size: 12,
                      weight: FontWeight.w500,
                      color: EncoreColors.amber,
                    ),
                  ),
                TextSpan(text: label),
              ],
            ),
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
