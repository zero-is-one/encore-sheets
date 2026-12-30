import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'encore_widgets.dart';

/// Small caps section heading, with an optional add button.
class SidebarSectionLabel extends StatelessWidget {
  const SidebarSectionLabel(this.text, {this.onAdd, super.key});

  final String text;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final label = Text(text, style: EncoreText.label());
    final add = onAdd;
    if (add == null) {
      return Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 4, 8),
        child: Row(children: [Expanded(child: label)]),
      );
    }
    // The + is drawn 24 × 24, but the row takes in the gap under it and
    // beside it, so its hit area can spill into them (see [HitArea]).
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SizedBox(
              height: 24,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: label,
              ),
            ),
          ),
          SizedBox(
            width: 28,
            height: 32,
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: HitArea(
                child: SizedBox.square(
                  dimension: 24,
                  child: Tap(
                    onTap: add,
                    tooltip: context.l10n.commonAdd,
                    radius: 6,
                    child: Center(
                      child: AppIcon(
                        TablerIcons.plus,
                        size: 11,
                        color: EncoreColors.textMuted,
                      ),
                    ),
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

/// One sidebar row: icon, label and a count on the right.
class SidebarNavItem extends StatelessWidget {
  const SidebarNavItem({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
    this.active = false,
    this.leading,
    this.countHighlight = false,
    this.trailing,
    this.onLongPress,
    this.height = usualHeight,
    super.key,
  });

  static const usualHeight = 40.0;

  final IconData icon;
  final String label;
  final String count;
  final VoidCallback onTap;
  final bool active;
  final Widget? leading;
  final bool countHighlight;

  /// Shown after the count (e.g. a lock).
  final Widget? trailing;
  final VoidCallback? onLongPress;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fg = active ? Colors.white : EncoreColors.textSecondary;
    return SizedBox(
      height: height,
      child: Tap(
        onTap: onTap,
        onLongPress: onLongPress,
        selected: active,
        color: active ? EncoreColors.fillRaised : Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              SizedBox(
                width: 16,
                child: Center(
                  child:
                      leading ??
                      AppIcon(
                        icon,
                        size: 13,
                        color: active ? EncoreColors.amber : fg,
                      ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: active ? FontWeight.w500 : FontWeight.w400,
                    color: fg,
                  ),
                ),
              ),
              Text(
                count,
                style: EncoreText.sans(
                  size: TextSize.caption,
                  weight: countHighlight ? FontWeight.w600 : FontWeight.w400,
                  color: countHighlight
                      ? EncoreColors.amber
                      : EncoreColors.textMuted,
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// How backups stand ([backup]), pinned at the bottom of the reader's
/// Tools menu under a divider.
class SidebarFooter extends StatelessWidget {
  const SidebarFooter({required this.backup, this.slim = false, super.key});

  /// The backup lines.
  final Widget backup;

  /// Less room around it, where there's little height.
  final bool slim;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: slim
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 4)
          : const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: EncoreColors.divider)),
      ),
      child: backup,
    );
  }
}
