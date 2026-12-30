import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'bookmark_index.dart';

/// The Bookmarks popover's sort: three icons (page, title, recently
/// opened) beside its search field, the one in use in amber.
class BookmarkSortIcons extends StatelessWidget {
  const BookmarkSortIcons({
    required this.sort,
    required this.onSort,
    super.key,
  });

  final BookmarkSort sort;
  final ValueChanged<BookmarkSort> onSort;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget icon(BookmarkSort s, IconData glyph, String tip) {
      final on = s == sort;
      return Tooltip(
        message: tip,
        child: SizedBox(
          width: 36,
          height: 34,
          child: Tap(
            onTap: () => onSort(s),
            radius: 8,
            color: on ? EncoreColors.amber : Colors.transparent,
            child: Center(
              child: AppIcon(
                glyph,
                size: 16,
                color: on ? EncoreColors.ink : EncoreColors.textTertiary,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: EncoreColors.fillRaised,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          icon(
            BookmarkSort.page,
            TablerIcons.sort_ascending_numbers,
            l10n.toolbarBookmarksSortPage,
          ),
          icon(
            BookmarkSort.title,
            TablerIcons.sort_a_z,
            l10n.toolbarBookmarksSortTitle,
          ),
          icon(
            BookmarkSort.recent,
            TablerIcons.history,
            l10n.toolbarBookmarksSortRecent,
          ),
        ],
      ),
    );
  }
}

/// The Bookmarks popover's last row: how many there are ([count], when
/// given), Import (a menu: the PDF's outline, and when given a CSV songbook
/// index, [onImportCsv], and a printed one, [onImportContents]) and Bookmark this page.
/// With [wrap], the count goes above the two buttons, and they go under
/// each other when they don't fit side by side.
class BookmarksFooter extends StatelessWidget {
  const BookmarksFooter({
    required this.onAdd,
    required this.onImportOutline,
    this.onImportCsv,
    this.onImportContents,
    this.count,
    this.wrap = false,
    super.key,
  });

  final String? count;
  final bool wrap;
  final VoidCallback onAdd;
  final VoidCallback onImportOutline;
  final VoidCallback? onImportCsv;
  final VoidCallback? onImportContents;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    PopupMenuItem<VoidCallback> item(
      IconData icon,
      String label,
      VoidCallback run,
    ) => PopupMenuItem(
      value: run,
      height: 40,
      child: Row(
        children: [
          AppIcon(icon, size: 14, color: EncoreColors.textTertiary),
          const SizedBox(width: 10),
          Flexible(
            child: Text(label, style: EncoreText.sans(size: TextSize.callout)),
          ),
        ],
      ),
    );

    final import = PopupMenuButton<VoidCallback>(
      tooltip: l10n.toolbarBookmarksImport,
      color: EncoreColors.ink,
      position: PopupMenuPosition.over,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      onSelected: (run) => run(),
      itemBuilder: (_) => [
        item(
          TablerIcons.list_tree,
          l10n.toolbarBookmarksImportOutline,
          onImportOutline,
        ),
        if (onImportCsv case final csv?)
          item(
            TablerIcons.file_spreadsheet,
            l10n.toolbarBookmarksImportCsv,
            csv,
          ),
        if (onImportContents case final contents?)
          item(
            TablerIcons.text_scan_2,
            l10n.toolbarBookmarksImportContents,
            contents,
          ),
      ],
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: EncoreColors.fillRaised,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              TablerIcons.file_import,
              size: 14,
              color: EncoreColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              l10n.toolbarBookmarksImport,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
    final add = AmberButton(
      label: l10n.toolbarBookmarksAdd,
      icon: TablerIcons.bookmark_plus,
      height: 38,
      radius: 10,
      fontSize: 13,
      horizontal: 12,
      onTap: onAdd,
    );
    final total = switch (count) {
      final c? => Padding(
        padding: const EdgeInsetsDirectional.only(start: 6),
        child: Text(
          c,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
        ),
      ),
      null => null,
    };
    if (wrap) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          ?total,
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: 8,
            overflowSpacing: 8,
            children: [import, add],
          ),
        ],
      );
    }
    return Row(
      children: [
        total == null ? const Spacer() : Expanded(child: total),
        import,
        const SizedBox(width: 8),
        add,
      ],
    );
  }
}
