import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../library_view.dart';
import 'score_controls.dart';

/// "Scores 16" heading with sort + layout controls and an optional [action]
/// at the right (or the drag hint when editing a setlist), then an optional
/// [toolbar] row and the filter chips. Without [onSort] or [onChip] (e.g.
/// the setlists list) the sort menu or chips are left out; with
/// [sortInChips] the sort menu is the first chip instead of in the heading.
class ScoresHeader extends StatelessWidget {
  const ScoresHeader({
    required this.title,
    required this.count,
    required this.layout,
    required this.onLayout,
    this.editing = false,
    this.sort = ScoreSort.recent,
    this.onSort,
    this.sortInChips = false,
    this.chip = 'All',
    this.onChip,
    this.layouts = const [ScoreLayout.grid, ScoreLayout.list],
    this.layoutBesideTitle = false,
    this.action,
    this.toolbar,
    super.key,
  });

  final String title;
  final int count;
  final bool editing;
  final ScoreSort sort;
  final ValueChanged<ScoreSort>? onSort;
  final bool sortInChips;
  final ScoreLayout layout;
  final ValueChanged<ScoreLayout> onLayout;
  final String chip;
  final ValueChanged<String>? onChip;

  /// Layouts offered by the toggle, in order.
  final List<ScoreLayout> layouts;

  /// Put the layout toggle right after the title instead of at the right.
  final bool layoutBesideTitle;

  /// Button at the right end of the heading row (e.g. Import).
  final Widget? action;

  /// Row between the heading and the chips (e.g. search).
  final Widget? toolbar;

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
              if (layoutBesideTitle)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 14,
                  children: [_title(), _toggle()],
                )
              else
                _title(),
              if (editing)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Fa(
                      FontAwesomeIcons.gripVertical,
                      size: 11,
                      color: EncoreColors.white(0.45),
                    ),
                    const SizedBox(width: 6),
                    Text('Drag to reorder · ', style: _hint),
                    Fa(
                      FontAwesomeIcons.xmark,
                      size: 11,
                      color: EncoreColors.white(0.45),
                    ),
                    Text(' to remove', style: _hint),
                  ],
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    if (onSort != null && !sortInChips)
                      SortMenu(sort: sort, onSort: onSort),
                    if (!layoutBesideTitle) _toggle(),
                    ?action,
                  ],
                ),
            ],
          ),
        ),
        if (toolbar case final toolbar?) ...[
          const SizedBox(height: 14),
          toolbar,
        ],
        if (onChip case final onChip? when !editing) ...[
          SizedBox(height: toolbar == null ? 16 : 12),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                if (onSort != null && sortInChips) ...[
                  SortMenu(sort: sort, onSort: onSort, chip: true),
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
                for (final c in sampleFilterChips) ...[
                  _chip(c, onChip),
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

  Widget _toggle() =>
      LayoutToggle(layout: layout, layouts: layouts, onLayout: onLayout);

  Widget _chip(String c, ValueChanged<String> onChip) {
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
            c,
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

  TextStyle get _hint =>
      EncoreText.sans(size: 12, color: EncoreColors.white(0.45));
}
