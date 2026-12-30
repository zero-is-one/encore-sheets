import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';

/// A folder in the Setlists list, as tall as a setlist's row: a tap opens
/// it in place ([open]) or closes it.
class SetlistFolderRow extends StatelessWidget {
  const SetlistFolderRow({
    required this.folder,
    required this.open,
    required this.onTap,
    this.target = false,
    this.holding = 0,
    this.onMenu,
    this.onLongPress,
    this.stacked = false,
    super.key,
  });

  final SetlistFolder folder;
  final bool open;
  final VoidCallback onTap;

  /// A dragged row would go into it.
  final bool target;

  /// In how many of its setlists the scores being added already are; said at
  /// the end of the row.
  final int holding;

  /// Opens its ⋯ menu, anchored to the button; no button without it.
  final ValueChanged<Rect>? onMenu;

  /// Holding the row, anchored to the row.
  final ValueChanged<Rect>? onLongPress;

  /// The count goes under the name, as in the setlists' rows.
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      expanded: open,
      child: Tap(
        onTap: onTap,
        onLongPress: switch (onLongPress) {
          final long? => () => long(rectOf(context)),
          null => null,
        },
        radius: 10,
        color: target
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : Colors.transparent,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(6, 10, 16, 10),
          child: Row(
            children: [
              AppIcon(
                open ? TablerIcons.chevron_down : TablerIcons.chevron_right,
                size: 12,
                color: EncoreColors.textTertiary,
                directional: true,
              ),
              const SizedBox(width: 8),
              AppIcon(
                open ? TablerIcons.folder_open : TablerIcons.folder,
                size: 16,
                color: EncoreColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(child: _text(l10n)),
              const SizedBox(width: 8),
              if (holding > 0)
                Text(
                  l10n.setlistFolderHolding(holding),
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    weight: FontWeight.w600,
                    color: EncoreColors.setlist,
                  ),
                ),
              if (onMenu case final menu?)
                Builder(
                  builder: (context) => RoundIconButton(
                    tooltip: l10n.commonMore,
                    size: 36,
                    iconSize: 15,
                    icon: TablerIcons.dots,
                    background: Colors.transparent,
                    foreground: EncoreColors.textMuted,
                    onTap: () => menu(rectOf(context)),
                  ),
                )
              else
                SizedBox(width: holding > 0 ? 0 : 36, height: 36),
            ],
          ),
        ),
      ),
    );
  }

  /// Name, then (or under it) how many setlists are in it.
  Widget _text(AppLocalizations l10n) {
    final name = Text(
      folder.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: TextSize.body,
        weight: FontWeight.w600,
        color: Colors.white,
      ),
    );
    final count = Text(
      l10n.setlistFolderCount(folder.count),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textMuted,
      ),
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [name, count],
      );
    }
    return Row(
      children: [
        Flexible(flex: 3, child: name),
        const SizedBox(width: 10),
        Flexible(flex: 2, child: count),
      ],
    );
  }
}
