import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'filters/filter_header_controls.dart';
import 'popover_controls.dart';

/// Heading of the Scores and Setlists popovers, on one line: "Scores 16"
/// (cut short with an ellipsis if it must), and at the right the [sort]
/// dropdown (a [SortChoice.menu]), the search and Filters icons,
/// then [action] (Select and create icons). The search button opens a
/// search field under the heading; closing it clears the search. The
/// filters that are on show as removable chips below. With [phone], the
/// title is never cut short: the buttons go under it when they must.
class BrowseHeader extends StatefulWidget {
  const BrowseHeader({
    required this.title,
    required this.count,
    required this.action,
    required this.searchHint,
    required this.onSearch,
    required this.onFilters,
    this.filtersOpen = false,
    this.activeFilters = const [],
    this.onClearFilters,
    this.sort,
    this.above,
    this.leading,
    this.heading,
    this.detail,
    this.tools = true,
    this.phone = false,
    this.searchShown = false,
    super.key,
  });

  /// Shows the dropdown and the search and Filters icons. Select mode hides
  /// them, leaving room for its Select all and Cancel.
  final bool tools;
  final bool phone;

  /// The search field always shows, with no button to open it.
  final bool searchShown;

  /// Shown over the heading (the library picker).
  final Widget? above;

  /// Shown before [title] (a back arrow).
  final Widget? leading;

  /// Shown in the place of [title] and [count].
  final Widget? heading;

  /// A line under the heading.
  final Widget? detail;

  final String title;

  /// Shown after [title]; null hides it (e.g. "3 selected").
  final int? count;
  final Widget action;
  final String searchHint;
  final ValueChanged<String> onSearch;

  /// Opens the Filters panel.
  final VoidCallback onFilters;
  final bool filtersOpen;
  final List<ActiveFilter> activeFilters;
  final VoidCallback? onClearFilters;

  /// The sort dropdown, if the list has one.
  final Widget? sort;

  @override
  State<BrowseHeader> createState() => _BrowseHeaderState();
}

class _BrowseHeaderState extends State<BrowseHeader> {
  bool _searching = false;

  void _toggleSearch() {
    setState(() => _searching = !_searching);
    if (!_searching) widget.onSearch('');
  }

  /// The matches show from the first one, wherever the list was scrolled.
  void _search(String query) {
    final position = Scrollable.maybeOf(context)?.position;
    if (position != null && position.pixels > 0) position.jumpTo(0);
    widget.onSearch(query);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final active = widget.activeFilters;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The picker's own padding is the gap above the title.
        ?widget.above,
        if (widget.phone)
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ?widget.leading,
                    Flexible(child: widget.heading ?? _title()),
                  ],
                ),
                Row(mainAxisSize: MainAxisSize.min, children: _buttons(l10n)),
              ],
            ),
          )
        else
          Row(
            children: [
              ?widget.leading,
              Expanded(child: widget.heading ?? _title()),
              const SizedBox(width: 8),
              ..._buttons(l10n),
            ],
          ),
        if (widget.detail case final detail?) ...[
          const SizedBox(height: 4),
          detail,
        ],
        if (_searching || widget.searchShown) ...[
          const SizedBox(height: 14),
          PopoverSearchField(
            hint: widget.searchHint,
            onSearch: _search,
            autofocus: !widget.searchShown,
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

  List<Widget> _buttons(AppLocalizations l10n) => [
    if (widget.tools) ...[
      if (widget.sort case final sort?) ...[
        sort,
        if (!widget.phone) const SizedBox(width: 6),
      ],
      if (!widget.searchShown)
        HeaderIconButton(
          icon: TablerIcons.search,
          tooltip: l10n.commonSearch,
          active: _searching,
          onTap: _toggleSearch,
        ),
      HeaderIconButton(
        icon: TablerIcons.adjustments_horizontal,
        tooltip: l10n.browseFilters,
        active: widget.filtersOpen || widget.activeFilters.isNotEmpty,
        badge: widget.activeFilters.length,
        onTap: widget.onFilters,
      ),
    ],
    widget.action,
  ];

  Widget _title() => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: widget.title,
          style: EncoreText.serif(size: TextSize.headline),
        ),
        if (widget.count != null)
          TextSpan(
            text: '  ${widget.count}',
            style: EncoreText.sans(
              size: TextSize.body,
              weight: FontWeight.w500,
              color: EncoreColors.textMuted,
            ),
          ),
      ],
    ),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
  );
}
