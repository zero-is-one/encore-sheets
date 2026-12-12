import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A row's chip on the score's side of the Display card: grey "All scores"
/// with a dashed circle (a lock while [locked]), or amber "This score" once
/// the score sets the row itself.
class DisplayPartChip extends StatelessWidget {
  const DisplayPartChip({
    required this.changed,
    this.locked = false,
    super.key,
  });

  final bool changed;

  /// The score has no options of its own, so the row can't change.
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DisplayChip(
      icon: changed
          ? TablerIcons.point_filled
          : locked
          ? TablerIcons.lock
          : TablerIcons.circle_dashed,
      text: changed ? l10n.displayChipThisScore : l10n.displayChipAllScores,
      color: changed ? EncoreColors.amber : EncoreColors.textTertiary,
      background: changed
          ? EncoreColors.amber.withValues(alpha: 0.16)
          : EncoreColors.fillRaised,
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
              size: TextSize.caption,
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
              size: TextSize.footnote,
              weight: FontWeight.w500,
              color: EncoreColors.amber,
            ),
          ),
        ),
      ),
    );
  }
}

/// A Display card's heading: the [title] and a close button.
class DisplayPanelHeader extends StatelessWidget {
  const DisplayPanelHeader({
    required this.title,
    required this.onClose,
    super.key,
  });

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.serif(size: TextSize.headline),
          ),
        ),
        RoundIconButton(
          icon: TablerIcons.x,
          tooltip: context.l10n.commonClose,
          size: 36,
          iconSize: 14,
          background: EncoreColors.fillRaised,
          onTap: onClose,
        ),
      ],
    );
  }
}
