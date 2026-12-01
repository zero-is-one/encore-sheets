import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'browse_controls.dart';
import 'browse_models.dart';
import 'filters/filter_header_controls.dart';
import 'popover_controls.dart';

/// Heading of the Scores and Setlists popovers: "Scores 16" with the
/// list/compact toggle beside it, and at the right the search, sort (with
/// [onSort]) and Filters buttons, then [action] (the create button). The
/// search button opens a search field under the heading; closing it clears
/// the search. The filters that are on show as removable chips below.
class BrowseHeader extends StatefulWidget {
  const BrowseHeader({
    required this.title,
    required this.count,
    required this.layout,
    required this.onLayout,
    required this.action,
    required this.searchHint,
    required this.onSearch,
    required this.onFilters,
    this.filtersOpen = false,
    this.activeFilters = const [],
    this.onClearFilters,
    this.sort = ScoreSort.recent,
    this.onSort,
    this.above,
    super.key,
  });

  /// Shown over the heading (the library picker).
  final Widget? above;

  final String title;

  /// Shown after [title]; null hides it (e.g. "3 selected").
  final int? count;
  final ListLayout layout;
  final ValueChanged<ListLayout> onLayout;
  final Widget action;
  final String searchHint;
  final ValueChanged<String> onSearch;

  /// Opens the Filters panel.
  final VoidCallback onFilters;
  final bool filtersOpen;
  final List<ActiveFilter> activeFilters;
  final VoidCallback? onClearFilters;
  final ScoreSort sort;
  final ValueChanged<ScoreSort>? onSort;

  @override
  State<BrowseHeader> createState() => _BrowseHeaderState();
}

class _BrowseHeaderState extends State<BrowseHeader> {
  bool _searching = false;

  void _toggleSearch() {
    setState(() => _searching = !_searching);
    if (!_searching) widget.onSearch('');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final onSort = widget.onSort;
    final active = widget.activeFilters;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.above case final above?) ...[
          above,
          const SizedBox(height: 6),
        ],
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
                  LayoutToggle(
                    layout: widget.layout,
                    onLayout: widget.onLayout,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  HeaderIconButton(
                    icon: TablerIcons.search,
                    tooltip: l10n.commonSearch,
                    active: _searching,
                    onTap: _toggleSearch,
                  ),
                  if (onSort != null)
                    SortMenu(sort: widget.sort, onSort: onSort),
                  HeaderIconButton(
                    icon: TablerIcons.adjustments_horizontal,
                    tooltip: l10n.browseFilters,
                    active: widget.filtersOpen || active.isNotEmpty,
                    badge: active.length,
                    onTap: widget.onFilters,
                  ),
                  const SizedBox(width: 2),
                  widget.action,
                ],
              ),
            ],
          ),
        ),
        if (_searching) ...[
          const SizedBox(height: 14),
          PopoverSearchField(
            hint: widget.searchHint,
            onSearch: widget.onSearch,
            autofocus: true,
          ),
        ],
        if (active.isNotEmpty) ...[
          const SizedBox(height: 12),
          ActiveFilterBar(
            filters: active,
            onClear: widget.onClearFilters ?? () {},
          ),
        ],
      ],
    );
  }

  Widget _title() => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: widget.title, style: EncoreText.serif(size: 22)),
        if (widget.count != null)
          TextSpan(
            text: '  ${widget.count}',
            style: EncoreText.sans(
              size: 14,
              weight: FontWeight.w500,
              color: EncoreColors.white(0.35),
            ),
          ),
      ],
    ),
  );
}
