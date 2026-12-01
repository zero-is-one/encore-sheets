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
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 4, 8),
      child: Row(
        children: [
          Expanded(child: Text(text, style: EncoreText.label())),
          if (onAdd != null)
            SizedBox.square(
              dimension: 24,
              child: Tap(
                onTap: onAdd,
                radius: 6,
                child: Center(
                  child: AppIcon(
                    TablerIcons.plus,
                    size: 11,
                    color: EncoreColors.white(0.5),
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
    final fg = active ? Colors.white : EncoreColors.white(0.7);
    return SizedBox(
      height: 40,
      child: Tap(
        onTap: onTap,
        onLongPress: onLongPress,
        color: active ? EncoreColors.white(0.09) : Colors.transparent,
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
                    size: 13.5,
                    weight: active ? FontWeight.w500 : FontWeight.w400,
                    color: fg,
                  ),
                ),
              ),
              Text(
                count,
                style: EncoreText.sans(
                  size: 11,
                  weight: countHighlight ? FontWeight.w600 : FontWeight.w400,
                  color: countHighlight
                      ? EncoreColors.amber
                      : EncoreColors.white(0.4),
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

/// Sync and storage status above the Settings and Support items (bottom of
/// the reader's Tools menu).
class SidebarFooter extends StatelessWidget {
  const SidebarFooter({
    required this.onSettings,
    required this.onSupport,
    this.onSync,
    super.key,
  });

  final VoidCallback onSettings;
  final VoidCallback onSupport;

  /// Tapping the sync status opens Sync.
  final VoidCallback? onSync;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: EncoreColors.white(0.06))),
      ),
      child: Column(
        children: [
          Tap(
            onTap: onSync,
            color: EncoreColors.white(0.04),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const AppIcon(
                        TablerIcons.cloud_filled,
                        size: 12,
                        color: EncoreColors.emerald,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          l10n.coreSidebarSynced(l10n.timeMinutesAgo(2)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EncoreText.sans(
                            size: 12,
                            color: EncoreColors.white(0.75),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: 0.23,
                      minHeight: 6,
                      backgroundColor: EncoreColors.white(0.1),
                      color: EncoreColors.white(0.5),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.coreSidebarStorageUsed(1.2, 5),
                    style: EncoreText.sans(
                      size: 10.5,
                      color: EncoreColors.white(0.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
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
