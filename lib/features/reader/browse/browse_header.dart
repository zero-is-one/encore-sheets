import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'browse_controls.dart';
import 'browse_models.dart';

/// Heading of the Scores and Setlists popovers: "Scores 16" with the
/// list/compact toggle beside it and [action] (the create button) at the
/// right, then [search], then (with [onChip]) a chip row: the sort menu
/// first (with [onSort]), then the era/tag filter chips.
class BrowseHeader extends StatelessWidget {
  const BrowseHeader({
    required this.title,
    required this.count,
    required this.layout,
    required this.onLayout,
    required this.action,
    required this.search,
    this.sort = ScoreSort.recent,
    this.onSort,
    this.chip = 'All',
    this.onChip,
    super.key,
  });

  final String title;

  /// Shown after [title]; null hides it (e.g. "3 selected").
  final int? count;
  final ListLayout layout;
  final ValueChanged<ListLayout> onLayout;
  final Widget action;
  final Widget search;
  final ScoreSort sort;
  final ValueChanged<ScoreSort>? onSort;
  final String chip;
  final ValueChanged<String>? onChip;

  @override
  Widget build(BuildContext context) {
    final onSort = this.onSort;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 14,
                children: [
                  _title(),
                  LayoutToggle(layout: layout, onLayout: onLayout),
                ],
              ),
              action,
            ],
          ),
        ),
        const SizedBox(height: 14),
        search,
        if (onChip case final onChip?) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (onSort != null) ...[
                  SortMenu(sort: sort, onSort: onSort),
                  Container(
                    width: 1,
                    height: 20,
                    margin: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    color: EncoreColors.white(0.12),
                  ),
                ],
                for (final c in Library.shared.filterChips) ...[
                  // "All" is the library's no-filter value; the rest are
                  // the scores' own eras and tags.
                  _chip(c, c == 'All' ? context.l10n.commonAll : c, onChip),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _title() => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: title, style: EncoreText.serif(size: 22)),
        if (count != null)
          TextSpan(
            text: '  $count',
            style: EncoreText.sans(
              size: 14,
              weight: FontWeight.w500,
              color: EncoreColors.white(0.35),
            ),
          ),
      ],
    ),
  );

  Widget _chip(String c, String label, ValueChanged<String> onChip) {
    final on = c == chip;
    return Tap(
      onTap: () => onChip(c),
      radius: 18,
      color: on ? Colors.white : EncoreColors.white(0.04),
      border: Border.all(color: on ? Colors.white : EncoreColors.white(0.1)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Center(
          child: Text(
            label,
            style: EncoreText.sans(
              size: 12.5,
              weight: FontWeight.w500,
              color: on ? EncoreColors.ink : EncoreColors.white(0.7),
            ),
          ),
        ),
      ),
    );
  }
}
