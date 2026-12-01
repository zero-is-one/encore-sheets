import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'browse_models.dart';

extension on ListLayout {
  String label(AppLocalizations l10n) => switch (this) {
    ListLayout.list => l10n.browseLayoutCovers,
    ListLayout.compact => l10n.browseLayoutCompact,
  };
}

/// How the list is shown, as a small dropdown in the popover heading: it
/// reads the current sort order ([sort], when the list has one) or else the
/// layout, and opens "Sort by" (with [onSort]) and "Layout" (cover tiles or
/// compact), a check on each current choice.
class ViewMenu extends StatelessWidget {
  const ViewMenu({
    required this.layout,
    required this.onLayout,
    this.sort,
    this.onSort,
    super.key,
  });

  final ListLayout layout;
  final ValueChanged<ListLayout> onLayout;
  final ScoreSort? sort;
  final ValueChanged<ScoreSort>? onSort;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sort = this.sort;
    final onSort = this.onSort;
    final sorts = sort != null && onSort != null;
    final label = sorts ? sort.label(l10n) : layout.label(l10n);
    PopupMenuItem<Object> heading(String text) => PopupMenuItem(
      enabled: false,
      height: 28,
      child: Text(
        text.toUpperCase(),
        style: EncoreText.label(color: EncoreColors.white(0.4)),
      ),
    );
    PopupMenuItem<Object> choice(Object value, String text, bool on) =>
        PopupMenuItem(
          value: value,
          height: 38,
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: on
                    ? const AppIcon(
                        TablerIcons.check,
                        size: 14,
                        color: EncoreColors.amber,
                      )
                    : null,
              ),
              const SizedBox(width: 6),
              Text(
                text,
                style: EncoreText.sans(
                  size: 13,
                  color: on ? EncoreColors.amber : null,
                ),
              ),
            ],
          ),
        );
    return PopupMenuButton<Object>(
      tooltip: l10n.browseViewTooltip,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.white(0.1)),
      ),
      onSelected: (v) => switch (v) {
        final ScoreSort s => onSort?.call(s),
        final ListLayout l => onLayout(l),
        _ => null,
      },
      itemBuilder: (_) => [
        if (sorts) ...[
          heading(l10n.browseSortBy),
          for (final s in ScoreSort.values) choice(s, s.label(l10n), s == sort),
          const PopupMenuDivider(),
        ],
        heading(l10n.browseLayoutHeading),
        for (final l in ListLayout.values)
          choice(l, l.label(l10n), l == layout),
      ],
      child: Container(
        height: 28,
        padding: const EdgeInsetsDirectional.only(start: 10, end: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: EncoreColors.white(0.18)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: EncoreText.sans(size: 12, weight: FontWeight.w500),
            ),
            const SizedBox(width: 6),
            AppIcon(
              TablerIcons.chevron_down,
              size: 11,
              color: EncoreColors.white(0.55),
            ),
          ],
        ),
      ),
    );
  }
}
