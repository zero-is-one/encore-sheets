import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../library_view.dart';

/// "Scores 16" heading with sort + layout controls (or the drag hint when
/// editing a setlist), followed by the filter chips. Without [onSort] or
/// [onChip] (e.g. the setlists list) the sort menu or chips are left out.
class ScoresHeader extends StatelessWidget {
  const ScoresHeader({
    required this.title,
    required this.count,
    required this.layout,
    required this.onLayout,
    this.editing = false,
    this.sort = ScoreSort.recent,
    this.onSort,
    this.chip = 'All',
    this.onChip,
    this.layouts = const [ScoreLayout.grid, ScoreLayout.list],
    this.toolbar,
    super.key,
  });

  /// Optional row between the heading and the chips (e.g. search + create).
  final Widget? toolbar;

  final String title;
  final int count;
  final bool editing;
  final ScoreSort sort;
  final ScoreLayout layout;
  final String chip;
  final ValueChanged<ScoreSort>? onSort;
  final ValueChanged<ScoreLayout> onLayout;
  final ValueChanged<String>? onChip;

  /// Layouts offered by the toggle, in order.
  final List<ScoreLayout> layouts;

  @override
  Widget build(BuildContext context) {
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
              Text.rich(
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
              ),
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
                  children: [
                    if (onSort case final onSort?) ...[
                      _SortMenu(sort: sort, onSort: onSort),
                      const SizedBox(width: 8),
                    ],
                    _LayoutToggle(
                      layout: layout,
                      layouts: layouts,
                      onLayout: onLayout,
                    ),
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
          const SizedBox(height: 16),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: sampleFilterChips.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final c = sampleFilterChips[i];
                final on = c == chip;
                return Tap(
                  onTap: () => onChip(c),
                  radius: 18,
                  color: on ? Colors.white : EncoreColors.white(0.04),
                  border: Border.all(
                    color: on ? Colors.white : EncoreColors.white(0.1),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Center(
                      child: Text(
                        c,
                        style: EncoreText.sans(
                          size: 12.5,
                          weight: FontWeight.w500,
                          color: on
                              ? EncoreColors.ink
                              : EncoreColors.white(0.7),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  TextStyle get _hint =>
      EncoreText.sans(size: 12, color: EncoreColors.white(0.45));
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.sort, required this.onSort});

  final ScoreSort sort;
  final ValueChanged<ScoreSort> onSort;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ScoreSort>(
      initialValue: sort,
      onSelected: onSort,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.white(0.1)),
      ),
      itemBuilder: (_) => [
        for (final s in ScoreSort.values)
          PopupMenuItem(
            value: s,
            child: Text(s.label, style: EncoreText.sans(size: 13)),
          ),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.only(left: 14, right: 12),
        decoration: BoxDecoration(
          color: EncoreColors.white(0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: EncoreColors.white(0.1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(sort.label, style: EncoreText.sans(size: 13)),
            const SizedBox(width: 12),
            Fa(
              FontAwesomeIcons.chevronDown,
              size: 10,
              color: EncoreColors.white(0.45),
            ),
          ],
        ),
      ),
    );
  }
}

class _LayoutToggle extends StatelessWidget {
  const _LayoutToggle({
    required this.layout,
    required this.layouts,
    required this.onLayout,
  });

  final ScoreLayout layout;
  final List<ScoreLayout> layouts;
  final ValueChanged<ScoreLayout> onLayout;

  @override
  Widget build(BuildContext context) {
    Widget button(ScoreLayout value, FaIconData icon) {
      final on = layout == value;
      return SizedBox(
        width: 36,
        height: 32,
        child: Tap(
          onTap: () => onLayout(value),
          radius: 8,
          color: on ? Colors.white : Colors.transparent,
          child: Center(
            child: Fa(
              icon,
              size: 13,
              color: on ? EncoreColors.ink : EncoreColors.white(0.6),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EncoreColors.white(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final l in layouts)
            button(l, switch (l) {
              ScoreLayout.grid => FontAwesomeIcons.grip,
              ScoreLayout.list => FontAwesomeIcons.list,
              ScoreLayout.compact => FontAwesomeIcons.bars,
            }),
        ],
      ),
    );
  }
}
