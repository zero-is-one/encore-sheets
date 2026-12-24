import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/color_dot.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'filter_list_picker.dart';

/// A titled group of options in the Filters panel: the title in a narrow
/// column beside the options, or on its own line above them when [stacked].
/// [dot] puts a colored dot before the title (a category's color). [onEdit]
/// adds Edit at the end of a [stacked] section's title line.
class FilterSection extends StatelessWidget {
  const FilterSection({
    required this.title,
    required this.child,
    this.stacked = false,
    this.dot,
    this.onEdit,
    super.key,
  }) : assert(onEdit == null || stacked, 'Edit needs the title line');

  /// Width of the title column beside the options.
  static const labelWidth = 88.0;

  final String title;
  final Widget child;
  final bool stacked;
  final Color? dot;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      title.toUpperCase(),
      style: EncoreText.sans(
        size: TextSize.caption,
        weight: FontWeight.w600,
        color: EncoreColors.textTertiary,
      ).copyWith(letterSpacing: 0.7),
    );
    final label = dot == null
        ? text
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: ColorDot(color: dot!),
              ),
              Flexible(child: text),
            ],
          );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // Edit's own height leaves most of the gap.
        spacing: onEdit == null ? 8 : 2,
        children: [
          if (onEdit case final edit?)
            Row(
              children: [
                Expanded(child: label),
                _EditLink(title: title, onTap: edit),
              ],
            )
          else
            label,
          child,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: labelWidth,
          child: Padding(
            padding: const EdgeInsets.only(top: 9, right: 8),
            child: label,
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// Edit at the end of a section's title line.
class _EditLink extends StatelessWidget {
  const _EditLink({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final edit = context.l10n.commonEdit;
    return Semantics(
      label: '$edit, $title',
      button: true,
      child: Tap(
        onTap: onTap,
        radius: 8,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: ExcludeSemantics(
            child: Text(
              edit,
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w500,
                color: EncoreColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One toggleable option: white when [selected]. [content] draws it in
/// place of [label], which screen readers still say.
class FilterChoiceChip extends StatelessWidget {
  const FilterChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.padding = 11,
    this.content,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// At each side of the label.
  final double padding;

  /// Given the color to draw in.
  final Widget Function(Color color)? content;

  @override
  Widget build(BuildContext context) {
    final color = selected ? EncoreColors.ink : EncoreColors.textPrimary;
    return Semantics(
      label: content == null ? null : label,
      selected: selected,
      button: true,
      child: SizedBox(
        height: 32,
        child: Tap(
          onTap: onTap,
          radius: 16,
          color: selected ? Colors.white : Colors.transparent,
          border: Border.all(
            color: selected ? Colors.white : EncoreColors.border,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: padding),
            child: Center(
              widthFactor: 1,
              child:
                  content?.call(color) ??
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        weight: FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The (value, label) [options] of a filter, those in [selected] on: a
/// wrap of [FilterChoiceChip]s, or past [longListAt] options a summary row
/// that opens a searchable checklist ([FilterListPicker]). [counts] (how
/// many items have each value) show in the checklist.
class FilterChoices<T> extends StatelessWidget {
  const FilterChoices({
    required this.options,
    required this.selected,
    required this.onToggle,
    this.counts,
    super.key,
  });

  /// More options than this get the checklist instead of chips.
  static const longListAt = 8;

  final List<(T, String)> options;
  final Set<T> selected;
  final ValueChanged<T> onToggle;
  final Map<T, int>? counts;

  @override
  Widget build(BuildContext context) {
    if (options.length > longListAt) {
      return FilterListPicker<T>(
        options: options,
        selected: selected,
        onToggle: onToggle,
        counts: counts,
      );
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (value, label) in options)
          FilterChoiceChip(
            label: label,
            selected: selected.contains(value),
            onTap: () => onToggle(value),
          ),
      ],
    );
  }
}

/// A row of mutually exclusive segments, [selected] white (null: none).
/// Tapping the selected one again is up to [onTap] (usually: clear).
class FilterSegments<T> extends StatelessWidget {
  const FilterSegments({
    required this.options,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final List<(T, String)> options;
  final T? selected;
  final ValueChanged<T> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          for (final (value, label) in options)
            Expanded(
              child: Semantics(
                selected: value == selected,
                button: true,
                child: SizedBox(
                  height: 34,
                  child: Tap(
                    onTap: () => onTap(value),
                    radius: 8,
                    color: value == selected
                        ? Colors.white
                        : Colors.transparent,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EncoreText.sans(
                            size: TextSize.footnote,
                            weight: FontWeight.w500,
                            color: value == selected
                                ? EncoreColors.ink
                                : EncoreColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
