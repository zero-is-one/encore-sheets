import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// One row of the Import menu: an icon tile, a title and an optional line
/// under it, and an optional trailing widget. [onTap] null: not tappable,
/// drawn dimmed.
class ImportMenuRow extends StatelessWidget {
  const ImportMenuRow({
    required this.icon,
    required this.title,
    this.detail,
    this.detailColor,
    this.detailLines = 1,
    this.onTap,
    this.trailing,
    this.tint = Colors.white,
    this.accent = false,
    this.directionalIcon = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? detail;

  /// The line under the title in another color (rose: signed out).
  final Color? detailColor;

  /// How many lines [detail] may take before it ends in an ellipsis.
  final int detailLines;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// The icon's colour; its tile is a faint wash of it.
  final Color tint;

  /// An amber "add" row: dashed tile, amber title.
  final bool accent;

  /// Mirrors the icon in right-to-left languages (back chevrons).
  final bool directionalIcon;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final iconColor = accent ? EncoreColors.amber : tint;
    final tile = SizedBox(
      width: 36,
      height: 36,
      child: Center(
        child: AppIcon(
          icon,
          size: 14,
          color: iconColor,
          directional: directionalIcon,
        ),
      ),
    );
    final row = Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          if (accent)
            DashedBox(
              radius: 8,
              color: EncoreColors.amber.withValues(alpha: 0.6),
              child: tile,
            )
          else
            DecoratedBox(
              decoration: BoxDecoration(
                color: tint == Colors.white
                    ? EncoreColors.fillRaised
                    : tint.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: tile,
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w500,
                    color: accent ? EncoreColors.amber : null,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    maxLines: detailLines,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: detailColor ?? EncoreColors.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
    if (!enabled) return Opacity(opacity: 0.6, child: row);
    return Tap(onTap: onTap, radius: 10, child: row);
  }
}

/// A small uppercase heading over a group of Import menu rows, with an
/// optional action at its end.
class ImportMenuHeading extends StatelessWidget {
  const ImportMenuHeading(this.text, {this.action, super.key});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 6, 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: EncoreText.sans(
              size: TextSize.caption,
              weight: FontWeight.w600,
              color: EncoreColors.textTertiary,
            ).copyWith(letterSpacing: 0.6),
          ),
        ),
        ?action,
      ],
    ),
  );
}

/// A hairline between groups of Import menu rows.
class ImportMenuDivider extends StatelessWidget {
  const ImportMenuDivider({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 1,
    margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    color: EncoreColors.fillRaised,
  );
}

/// A small text button at the end of a heading or row ("Manage",
/// "Disconnect", "Sign in").
class ImportMenuTextAction extends StatelessWidget {
  const ImportMenuTextAction(this.text, this.onTap, {this.color, super.key});

  final String text;
  final VoidCallback? onTap;

  /// Defaults to a quiet white.
  final Color? color;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 8,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Text(
        text,
        style: EncoreText.sans(
          size: TextSize.caption,
          weight: FontWeight.w500,
          color: color ?? EncoreColors.textTertiary,
        ),
      ),
    ),
  );
}

/// A pill at the end of a heading or row ("Offline").
class ImportMenuBadge extends StatelessWidget {
  const ImportMenuBadge(this.text, {this.icon, super.key});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: EncoreColors.fillRaised,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        if (icon != null)
          AppIcon(icon!, size: 10, color: EncoreColors.textSecondary),
        Text(
          text,
          style: EncoreText.sans(
            size: TextSize.caption,
            color: EncoreColors.textSecondary,
          ),
        ),
      ],
    ),
  );
}
