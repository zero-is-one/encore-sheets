import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A pill in the corner, such as the Back pill after a jump. With a
/// [lead] ("3 of 5", in amber, at the far right) it names a setlist
/// piece.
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
          // The name on the left and the number always at the far right,
          // in any language: a long name shortens rather than move it.
          child: Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: TextDirection.ltr,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 12, weight: FontWeight.w500),
                ),
              ),
              if (lead case final l?)
                Text(
                  '  ·  $l',
                  maxLines: 1,
                  style: EncoreText.sans(
                    size: 12,
                    weight: FontWeight.w500,
                    color: EncoreColors.amber,
                  ),
                ),
            ],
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
    message: context.l10n.overlayFaceGestures,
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

/// "‹ p. 2 / 4 ›" pill for turning pages while placing a jump link. Pages
/// run left to right in every language, so it never mirrors.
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
      textDirection: TextDirection.ltr,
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

/// Small cast mark by the page pill while the score is presented on
/// another display.
class PresentingChip extends StatelessWidget {
  const PresentingChip({required this.name, super.key});

  final String name;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.l10n.overlayPresenting(name),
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
