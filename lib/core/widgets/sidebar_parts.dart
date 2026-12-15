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
    super.key,
  });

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

  @override
  Widget build(BuildContext context) {
    final fg = active ? Colors.white : EncoreColors.textSecondary;
    return SizedBox(
      height: 40,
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

/// How backups stand ([backup]) above the Settings and Support items (bottom of the reader's Tools menu).
class SidebarFooter extends StatelessWidget {
  const SidebarFooter({
    required this.onSettings,
    required this.onSupport,
    this.backup,
    super.key,
  });

  final VoidCallback onSettings;
  final VoidCallback onSupport;

  /// The backup lines, with the space under them.
  final Widget? backup;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: EncoreColors.divider)),
      ),
      child: Column(
        children: [
          ?backup,
          SidebarNavItem(
            icon: TablerIcons.settings,
            label: l10n.coreSidebarSettings,
            count: '',
            onTap: onSettings,
          ),
          SidebarNavItem(
            icon: TablerIcons.help_circle,
            label: l10n.coreSidebarSupport,
            count: '',
            onTap: onSupport,
          ),
        ],
      ),
    );
  }
}
