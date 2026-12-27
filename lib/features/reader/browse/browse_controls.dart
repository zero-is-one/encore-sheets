import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'browse_models.dart';
import 'filters/filter_header_controls.dart';

/// A list's sort order for [BrowseHeader]: its [options], the [current]
/// one, and [onSort]. With [onAscending], an arrow button beside the
/// dropdown flips the order.
class SortChoice<T extends Object> {
  const SortChoice({
    required this.options,
    required this.current,
    required this.label,
    required this.onSort,
    this.ascending = true,
    this.onAscending,
  });

  final List<T> options;
  final T current;
  final String Function(T sort, AppLocalizations l10n) label;
  final ValueChanged<T> onSort;
  final bool ascending;
  final ValueChanged<bool>? onAscending;

  /// The Scores popover's, with its order button.
  static SortChoice<ScoreSort> scores(ScoreBrowse view, VoidCallback changed) =>
      SortChoice(
        options: ScoreSort.values,
        current: view.sort,
        label: (s, l10n) => s.label(l10n),
        onSort: (s) {
          view.sortBy(s);
          ScoreBrowse.save();
          changed();
        },
        ascending: view.ascending,
        onAscending: (a) {
          view.ascending = a;
          ScoreBrowse.save();
          changed();
        },
      );

  /// The Setlists popover's, with its order button (none for Manual, or
  /// without [order]).
  static SortChoice<SetlistSort> setlists(
    SetlistBrowse view,
    VoidCallback changed, {
    bool order = true,
  }) => SortChoice(
    options: SetlistSort.values,
    current: view.sort,
    label: (s, l10n) => s.label(l10n),
    onSort: (s) {
      view
        ..sortBy(s)
        ..save();
      changed();
    },
    ascending: view.ascending,
    onAscending: !order || view.sort == SetlistSort.mine
        ? null
        : (a) {
            view
              ..ascending = a
              ..save();
            changed();
          },
  );

  Widget menu() => SortMenu<T>(choice: this);
}

/// The sort order as a small dropdown in the popover heading: it reads the
/// current order and opens "Sort by" with a check on it; then, with
/// [SortChoice.onAscending], the Ascending / Descending button.
class SortMenu<T extends Object> extends StatelessWidget {
  const SortMenu({required this.choice, super.key});

  final SortChoice<T> choice;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final onAscending = choice.onAscending;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _dropdown(l10n),
        if (onAscending != null) ...[
          const SizedBox(width: 2),
          HeaderIconButton(
            icon: choice.ascending
                ? TablerIcons.sort_ascending
                : TablerIcons.sort_descending,
            tooltip: choice.ascending
                ? l10n.browseSortAscending
                : l10n.browseSortDescending,
            onTap: () => onAscending(!choice.ascending),
          ),
        ],
      ],
    );
  }

  Widget _dropdown(AppLocalizations l10n) {
    PopupMenuItem<T> choiceItem(T value) {
      final on = value == choice.current;
      return PopupMenuItem(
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
              choice.label(value, l10n),
              style: EncoreText.sans(
                size: TextSize.callout,
                color: on ? EncoreColors.amber : null,
              ),
            ),
          ],
        ),
      );
    }

    return PopupMenuButton<T>(
      tooltip: l10n.browseSortBy,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      onSelected: choice.onSort,
      itemBuilder: (_) => [
        PopupMenuItem<T>(
          enabled: false,
          height: 28,
          child: Text(
            l10n.browseSortBy.toUpperCase(),
            style: EncoreText.label(),
          ),
        ),
        for (final s in choice.options) choiceItem(s),
      ],
      child: Container(
        height: 28,
        padding: const EdgeInsetsDirectional.only(start: 10, end: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: EncoreColors.fillStrong),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              choice.label(choice.current, l10n),
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 6),
            AppIcon(
              TablerIcons.chevron_down,
              size: 11,
              color: EncoreColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
