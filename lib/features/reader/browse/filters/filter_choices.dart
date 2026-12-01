import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// A titled group of options in the Filters panel.
class FilterSection extends StatelessWidget {
  const FilterSection({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(
          title.toUpperCase(),
          style: EncoreText.sans(
            size: 11,
            weight: FontWeight.w600,
            color: EncoreColors.white(0.55),
          ).copyWith(letterSpacing: 0.9),
        ),
        child,
      ],
    );
  }
}

/// One toggleable option: white when [selected].
class FilterChoiceChip extends StatelessWidget {
  const FilterChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: SizedBox(
        height: 34,
        child: Tap(
          onTap: onTap,
          radius: 17,
          color: selected ? Colors.white : Colors.transparent,
          border: Border.all(
            color: selected ? Colors.white : EncoreColors.white(0.14),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: EncoreText.sans(
                  size: 12.5,
                  weight: FontWeight.w500,
                  color: selected ? EncoreColors.ink : EncoreColors.white(0.78),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A wrap of [FilterChoiceChip]s: (value, label) [options], those in
/// [selected] on. Past [collapsedCount] options it shows the first ones
/// (and any selected) with a "+N more" chip.
class FilterChoices<T> extends StatefulWidget {
  const FilterChoices({
    required this.options,
    required this.selected,
    required this.onToggle,
    this.collapsedCount = 8,
    super.key,
  });

  final List<(T, String)> options;
  final Set<T> selected;
  final ValueChanged<T> onToggle;
  final int collapsedCount;

  @override
  State<FilterChoices<T>> createState() => _FilterChoicesState<T>();
}

class _FilterChoicesState<T> extends State<FilterChoices<T>> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final all = widget.options;
    final collapsible = all.length > widget.collapsedCount + 1;
    final shown = !collapsible || _expanded
        ? all
        : [
            for (final (i, o) in all.indexed)
              if (i < widget.collapsedCount || widget.selected.contains(o.$1))
                o,
          ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (value, label) in shown)
          FilterChoiceChip(
            label: label,
            selected: widget.selected.contains(value),
            onTap: () => widget.onToggle(value),
          ),
        if (collapsible)
          _MoreChip(
            label: _expanded
                ? l10n.browseFilterFewer
                : l10n.browseFilterMore(all.length - shown.length),
            onTap: () => setState(() => _expanded = !_expanded),
          ),
      ],
    );
  }
}

class _MoreChip extends StatelessWidget {
  const _MoreChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: Tap(
        onTap: onTap,
        radius: 17,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: EncoreText.sans(
                size: 12.5,
                weight: FontWeight.w500,
                color: EncoreColors.amber,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
