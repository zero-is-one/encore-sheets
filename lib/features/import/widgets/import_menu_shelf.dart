import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../other_apps/other_app.dart';
import 'import_menu_row.dart';

/// The Import menu's quiet shelf of rarely used ways in: a blank template,
/// free scores from IMSLP and other apps' backups. Beside the main list when the menu is wide
/// ([side]), under it when narrow.
class ImportMenuShelf extends StatelessWidget {
  const ImportMenuShelf({
    required this.side,
    required this.onTemplates,
    this.onImslp,
    this.onOtherApp,
    super.key,
  });

  final bool side;
  final VoidCallback onTemplates;

  /// Opens the IMSLP popup; null (offline): the row is dimmed.
  final VoidCallback? onImslp;

  /// Imports a backup from another app; null: those rows are dimmed.
  final ValueChanged<OtherApp>? onOtherApp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final edge = BorderSide(color: EncoreColors.divider);
    final pick = onOtherApp;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: EncoreColors.fillFaint,
        border: side ? BorderDirectional(start: edge) : Border(top: edge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ImportMenuHeading(l10n.importSectionAlso),
            ImportMenuMini(
              icon: TablerIcons.template,
              label: l10n.importShelfTemplate,
              chevron: true,
              onTap: onTemplates,
            ),
            ImportMenuMini(
              icon: TablerIcons.books,
              label: l10n.importShelfImslp,
              detail: l10n.importShelfImslpDetail,
              chevron: true,
              onTap: onImslp,
            ),
            for (final app in OtherApp.values)
              ImportMenuMini(
                icon: TablerIcons.arrows_exchange,
                label: app.label(l10n),
                onTap: pick == null ? null : () => pick(app),
              ),
            if (side)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                child: Text(
                  l10n.importShelfNote,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ).copyWith(height: 1.45),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A compact Import menu row: a small icon without a tile and one line of
/// quiet text, for the shelf's secondary entries.
class ImportMenuMini extends StatelessWidget {
  const ImportMenuMini({
    required this.icon,
    required this.label,
    this.detail,
    this.onTap,
    this.chevron = false,
    super.key,
  });

  final IconData icon;
  final String label;

  /// Quieter words after [label] ("free scores").
  final String? detail;
  final VoidCallback? onTap;

  /// Opens a list in place.
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final quiet = EncoreColors.textMuted;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          spacing: 10,
          children: [
            AppIcon(icon, size: 14, color: quiet),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: label,
                  children: [
                    if (detail != null)
                      TextSpan(
                        text: '  ${detail!}',
                        style: EncoreText.sans(
                          size: TextSize.caption,
                          color: quiet,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textSecondary,
                ),
              ),
            ),
            if (chevron)
              AppIcon(
                TablerIcons.chevron_right,
                size: 14,
                color: quiet,
                directional: true,
              ),
          ],
        ),
      ),
    );
    if (onTap == null) return Opacity(opacity: 0.6, child: row);
    return Tap(onTap: onTap, radius: 8, child: row);
  }
}
