import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// A filter that is on, as a removable chip under the popover heading.
typedef ActiveFilter = ({String label, VoidCallback onRemove});

/// Plain icon button in the popover heading (search, sort, filters,
/// layout, select): no box, just the icon on a touch-sized target.
/// [active] draws it amber; [badge] puts a count on its corner.
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.badge = 0,
    this.color,
    super.key,
  });

  /// Width and height of the touch target.
  static const size = 36.0;

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;
  final int badge;

  /// The icon's colour when not [active].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: size,
      height: size,
      child: Tap(
        onTap: onTap,
        radius: 10,
        child: Center(
          child: AppIcon(
            icon,
            size: 15,
            color: active
                ? EncoreColors.amber
                : color ?? EncoreColors.textPrimary,
          ),
        ),
      ),
    );
    return Tooltip(
      message: tooltip,
      child: badge == 0
          ? button
          : Stack(
              clipBehavior: Clip.none,
              children: [
                button,
                Positioned(
                  top: -3,
                  right: -3,
                  child: IgnorePointer(child: CountBadge(count: badge)),
                ),
              ],
            ),
    );
  }
}

/// Small amber count on the corner of the Filters button.
class CountBadge extends StatelessWidget {
  const CountBadge({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 18),
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: EncoreColors.amber,
        borderRadius: BorderRadius.circular(9),
      ),
      alignment: Alignment.center,
      child: Text(
        '$count',
        style: EncoreText.sans(
          size: TextSize.caption,
          weight: FontWeight.w600,
          color: EncoreColors.ink,
        ),
      ),
    );
  }
}

/// The filters that are on, one amber chip each (tap to remove), then
/// Clear all.
class ActiveFilterBar extends StatelessWidget {
  const ActiveFilterBar({
    required this.filters,
    required this.onClear,
    super.key,
  });

  final List<ActiveFilter> filters;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 32,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final f in filters) ...[
            ActiveFilterChip(filter: f),
            const SizedBox(width: 8),
          ],
          Tap(
            onTap: onClear,
            radius: 16,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                widthFactor: 1,
                child: Text(
                  context.l10n.browseFilterClearAll,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    weight: FontWeight.w500,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One filter that is on, in amber; a tap removes it.
class ActiveFilterChip extends StatelessWidget {
  const ActiveFilterChip({required this.filter, super.key});

  final ActiveFilter filter;

  @override
  Widget build(BuildContext context) {
    const text = Color(0xFFF5D48A);
    return Tap(
      onTap: filter.onRemove,
      radius: 16,
      color: EncoreColors.amber.withValues(alpha: 0.14),
      border: Border.all(color: EncoreColors.amber.withValues(alpha: 0.4)),
      child: Padding(
        padding: const EdgeInsets.only(left: 13, right: 9),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                filter.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  weight: FontWeight.w500,
                  color: text,
                ),
              ),
            ),
            const AppIcon(TablerIcons.x, size: 10, color: text),
          ],
        ),
      ),
    );
  }
}
