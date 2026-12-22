import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/values/value_match.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../popover_controls.dart';

/// A filter with many values (composers, tags): one summary row naming
/// what is on ("Chopin, Debussy", or "Any"), which opens a searchable
/// checklist below it. The values that were on when it opened come first.
class FilterListPicker<T> extends StatefulWidget {
  const FilterListPicker({
    required this.options,
    required this.selected,
    required this.onToggle,
    this.counts,
    super.key,
  });

  /// Rows the checklist shows before it scrolls.
  static const visibleRows = 7;

  final List<(T, String)> options;
  final Set<T> selected;
  final ValueChanged<T> onToggle;
  final Map<T, int>? counts;

  @override
  State<FilterListPicker<T>> createState() => _FilterListPickerState<T>();
}

class _FilterListPickerState<T> extends State<FilterListPicker<T>> {
  bool _open = false;
  String _query = '';

  /// The values on when the list opened, kept first while it is open so
  /// rows don't jump as they are ticked.
  Set<T> _pinned = const {};

  void _toggleOpen() => setState(() {
    _open = !_open;
    _query = '';
    _pinned = {...widget.selected};
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final on = [
      for (final (v, label) in widget.options)
        if (widget.selected.contains(v)) label,
    ];
    final summary = Semantics(
      button: true,
      expanded: _open,
      child: SizedBox(
        height: 34,
        child: Tap(
          onTap: _toggleOpen,
          radius: 8,
          child: Padding(
            padding: const EdgeInsets.only(left: 2, right: 6),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    on.isEmpty ? l10n.browseFilterAny : on.join(', '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      weight: on.isEmpty ? FontWeight.w400 : FontWeight.w500,
                      color: on.isEmpty
                          ? EncoreColors.textTertiary
                          : EncoreColors.amber,
                    ),
                  ),
                ),
                Text(
                  '${widget.options.length}',
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
                AppIcon(
                  _open ? TablerIcons.chevron_up : TablerIcons.chevron_down,
                  size: 13,
                  color: EncoreColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!_open) return summary;

    final q = foldValue(_query);
    final rows = [
      for (final first in [true, false])
        for (final o in widget.options)
          if (_pinned.contains(o.$1) == first &&
              (q.isEmpty || foldValue(o.$2).contains(q)))
            o,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        summary,
        const SizedBox(height: 6),
        PopoverSearchField(
          hint: l10n.commonSearch,
          onSearch: (s) => setState(() => _query = s),
        ),
        const SizedBox(height: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(
            maxHeight: _CheckRow.height * FilterListPicker.visibleRows,
          ),
          child: ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemExtent: _CheckRow.height,
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final (value, label) = rows[i];
              return _CheckRow(
                label: label,
                count: widget.counts?[value],
                selected: widget.selected.contains(value),
                onTap: () => widget.onToggle(value),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  static const height = 40.0;

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: selected,
      child: Tap(
        onTap: onTap,
        radius: 8,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            spacing: 10,
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: selected ? EncoreColors.amber : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    width: 1.5,
                    color: selected
                        ? EncoreColors.amber
                        : EncoreColors.iconFaint,
                  ),
                ),
                child: selected
                    ? const Center(
                        child: AppIcon(
                          TablerIcons.check,
                          size: 12,
                          color: EncoreColors.ink,
                        ),
                      )
                    : null,
              ),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: EncoreColors.textPrimary,
                  ),
                ),
              ),
              if (count != null)
                Text(
                  '$count',
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
