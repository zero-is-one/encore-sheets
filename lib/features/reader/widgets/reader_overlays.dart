import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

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

/// Green camera dot by the page pill while face gestures turn pages.
class FaceDot extends StatelessWidget {
  const FaceDot({super.key});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Face gestures are on',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          SizedBox.square(
            dimension: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: EncoreColors.emerald,
                shape: BoxShape.circle,
              ),
            ),
          ),
          AppIcon(TablerIcons.camera, size: 12, color: EncoreColors.emerald),
        ],
      ),
    ),
  );
}

/// "‹ p. 2 / 4 ›" pill for turning pages while placing a jump link.
class PagerPill extends StatelessWidget {
  const PagerPill({required this.label, required this.onStep, super.key});

  final String label;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) => FrostedPanel(
    radius: 24,
    padding: const EdgeInsets.all(4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RoundIconButton(
          icon: TablerIcons.chevron_left,
          size: 40,
          iconSize: 14,
          background: Colors.transparent,
          onTap: () => onStep(-1),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(label, style: EncoreText.sans(size: 13)),
        ),
        RoundIconButton(
          icon: TablerIcons.chevron_right,
          size: 40,
          iconSize: 14,
          background: Colors.transparent,
          onTap: () => onStep(1),
        ),
      ],
    ),
  );
}

/// Slower · pause · faster, by the page pill while automatic scrolling
/// runs and the controls are up.
class ScrollPill extends StatelessWidget {
  const ScrollPill({
    required this.seconds,
    required this.onSlower,
    required this.onStop,
    required this.onFaster,
    super.key,
  });

  final int seconds;
  final VoidCallback onSlower;
  final VoidCallback onStop;
  final VoidCallback onFaster;

  @override
  Widget build(BuildContext context) {
    Widget button(
      IconData icon,
      String tip,
      VoidCallback onTap, {
      bool on = false,
    }) => Tooltip(
      message: tip,
      child: RoundIconButton(
        icon: icon,
        size: 32,
        iconSize: 12,
        background: on ? EncoreColors.amber : Colors.transparent,
        foreground: on ? EncoreColors.ink : Colors.white,
        onTap: onTap,
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(19),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(TablerIcons.minus, 'Slower ($seconds s a screen)', onSlower),
          button(TablerIcons.player_pause, 'Stop scrolling', onStop, on: true),
          button(TablerIcons.plus, 'Faster', onFaster),
        ],
      ),
    );
  }
}

/// Small cast mark by the page pill while the score is presented on
/// another display.
class PresentingChip extends StatelessWidget {
  const PresentingChip({required this.name, super.key});

  final String name;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Presenting on $name',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const AppIcon(
        TablerIcons.cast,
        size: 12,
        color: EncoreColors.amber,
      ),
    ),
  );
}
