import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A row's chip on a score's own Display card: grey "Uses default" with a
/// dashed circle, or amber "Changed" once the score sets the row itself.
class DisplayPartChip extends StatelessWidget {
  const DisplayPartChip({required this.changed, super.key});

  final bool changed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DisplayChip(
      icon: changed ? TablerIcons.point_filled : TablerIcons.circle_dashed,
      text: changed ? l10n.displayChanged : l10n.displayUsesDefault,
      color: changed ? EncoreColors.amber : EncoreColors.white(0.55),
      background: changed
          ? EncoreColors.amber.withValues(alpha: 0.16)
          : EncoreColors.white(0.07),
    );
  }
}

/// A small rounded label with an icon, beside a Display card heading.
class DisplayChip extends StatelessWidget {
  const DisplayChip({
    required this.text,
    required this.color,
    required this.background,
    this.icon,
    super.key,
  });

  final IconData? icon;
  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          if (icon case final i?) AppIcon(i, size: 10, color: color),
          Text(
            text,
            style: EncoreText.sans(
              size: 10,
              weight: FontWeight.w600,
              color: color,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Use default", at the end of a changed row's heading line.
class UseDefaultLink extends StatelessWidget {
  const UseDefaultLink({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(
            context.l10n.displayUseDefault,
            style: EncoreText.sans(
              size: 12,
              weight: FontWeight.w500,
              color: EncoreColors.amber,
            ),
          ),
        ),
      ),
    );
  }
}

/// A Display card's heading: a small [eyebrow] over the [title], and a close
/// button that fades out with [closeOpacity] (the defaults card behind a
/// score's own).
class DisplayPanelHeader extends StatelessWidget {
  const DisplayPanelHeader({
    required this.title,
    required this.onClose,
    this.eyebrow,
    this.eyebrowColor,
    this.closeOpacity = 1,
    super.key,
  });

  final String? eyebrow;
  final Color? eyebrowColor;
  final String title;
  final VoidCallback onClose;
  final double closeOpacity;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow case final e?) ...[
                Text(
                  e,
                  style: EncoreText.label(
                    size: 11,
                    color: eyebrowColor ?? EncoreColors.white(0.45),
                  ),
                ),
                const SizedBox(height: 2),
              ],
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.serif(size: 20),
              ),
            ],
          ),
        ),
        Opacity(
          opacity: closeOpacity,
          child: IgnorePointer(
            ignoring: closeOpacity < 1,
            child: RoundIconButton(
              icon: TablerIcons.x,
              size: 36,
              iconSize: 14,
              background: EncoreColors.white(0.08),
              onTap: onClose,
            ),
          ),
        ),
      ],
    );
  }
}

/// The full-width button at the foot of a Display card.
class DisplayFootButton extends StatelessWidget {
  const DisplayFootButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.chevron = false,
    super.key,
  });

  final IconData icon;
  final Color? iconColor;
  final String label;
  final VoidCallback onTap;

  /// Ends in a chevron: it leads somewhere.
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Tap(
        onTap: onTap,
        radius: 14,
        color: EncoreColors.white(0.07),
        border: Border.all(color: EncoreColors.white(0.1)),
        child: SizedBox(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              spacing: 12,
              children: [
                AppIcon(icon, size: 16, color: iconColor ?? Colors.white),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(size: 14, weight: FontWeight.w500),
                  ),
                ),
                if (chevron)
                  AppIcon(
                    TablerIcons.chevron_right,
                    size: 14,
                    color: EncoreColors.white(0.6),
                    directional: true,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Laid over the defaults card as a score takes over: a dashed circle
/// (not in use) and what that means.
class DefaultsPausedOverlay extends StatelessWidget {
  const DefaultsPausedOverlay({required this.scoreTitle, super.key});

  final String scoreTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: EncoreColors.night.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: const BoxDecoration(
                  color: EncoreColors.amber,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: AppIcon(
                    TablerIcons.circle_dashed,
                    size: 30,
                    color: EncoreColors.ink,
                  ),
                ),
              ),
              Text(
                l10n.displayDefaultsPaused,
                textAlign: TextAlign.center,
                style: EncoreText.serif(size: 20),
              ),
              Text(
                l10n.displayDefaultsPausedNote(scoreTitle),
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: 13,
                  color: EncoreColors.white(0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
