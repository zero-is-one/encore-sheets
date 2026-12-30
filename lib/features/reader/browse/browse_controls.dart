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

  /// The dropdown; with [icon], one icon that holds the order too.
  Widget menu({bool icon = false}) => SortMenu<T>(choice: this, icon: icon);
}

/// The sort order as a small dropdown in the popover heading: it reads the
/// current order and opens "Sort by" with a check on it; then, with
/// [SortChoice.onAscending], the Ascending / Descending button. With
/// [icon], one icon button whose menu has both.
class SortMenu<T extends Object> extends StatelessWidget {
  const SortMenu({required this.choice, this.icon = false, super.key});

  final SortChoice<T> choice;
  final bool icon;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (icon) return _iconMenu(l10n);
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

  static ShapeBorder get _shape => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
    side: BorderSide(color: EncoreColors.border),
  );

  static PopupMenuItem<V> _item<V>(V value, String label, {required bool on}) =>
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
            Flexible(
              child: Text(
                label,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: on ? EncoreColors.amber : null,
                ),
              ),
            ),
          ],
        ),
      );

  static PopupMenuItem<V> _heading<V>(AppLocalizations l10n) => PopupMenuItem(
    enabled: false,
    height: 28,
    child: Text(l10n.browseSortBy.toUpperCase(), style: EncoreText.label()),
  );

  Widget _iconMenu(AppLocalizations l10n) => PopupMenuButton<VoidCallback>(
    tooltip: l10n.browseSortBy,
    color: EncoreColors.ink,
    position: PopupMenuPosition.under,
    shape: _shape,
    onSelected: (run) => run(),
    itemBuilder: (_) => [
      _heading(l10n),
      for (final s in choice.options)
        _item(
          () => choice.onSort(s),
          choice.label(s, l10n),
          on: s == choice.current,
        ),
      if (choice.onAscending case final onAscending?) ...[
        const PopupMenuDivider(),
        for (final up in [true, false])
          _item(
            () => onAscending(up),
            up ? l10n.browseSortAscending : l10n.browseSortDescending,
            on: up == choice.ascending,
          ),
      ],
    ],
    child: SizedBox.square(
      dimension: HeaderIconButton.size,
      child: Center(
        child: AppIcon(
          TablerIcons.arrows_sort,
          size: 15,
          color: EncoreColors.textPrimary,
        ),
      ),
    ),
  );

  Widget _dropdown(AppLocalizations l10n) {
    return PopupMenuButton<T>(
      tooltip: l10n.browseSortBy,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: _shape,
      onSelected: choice.onSort,
      itemBuilder: (_) => [
        _heading(l10n),
        for (final s in choice.options)
          _item(s, choice.label(s, l10n), on: s == choice.current),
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
