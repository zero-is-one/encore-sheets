import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Quick-fact tile at the top of the properties pane: a small caps label
/// over its value (a scale or a short field).
class DetailsTile extends StatelessWidget {
  const DetailsTile({required this.label, required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    height: 72,
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
    decoration: BoxDecoration(
      color: EncoreColors.fillFaint,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          label.toUpperCase(),
          style: EncoreText.label(color: EncoreColors.textTertiary),
        ),
        child,
      ],
    ),
  );
}

/// A labelled box around a field: the label above, the field in a
/// rounded, lightly filled box.
class DetailsBoxField extends StatelessWidget {
  const DetailsBoxField({required this.label, required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      DetailsFieldLabel(label),
      Container(
        height: 44,
        alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: EncoreColors.fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: EncoreColors.divider),
        ),
        child: child,
      ),
    ],
  );
}

/// Muted label over a field.
class DetailsFieldLabel extends StatelessWidget {
  const DetailsFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textSecondary,
    ),
  );
}

/// Tappable scale of [max] marks; tapping the current value clears it.
class DetailsScale extends StatelessWidget {
  const DetailsScale({
    required this.value,
    required this.max,
    required this.onChanged,
    required this.mark,
    super.key,
  });

  final int value;
  final int max;
  final ValueChanged<int> onChanged;
  final Widget Function(bool on) mark;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= max; i++)
        Tap(
          onTap: () => onChanged(value == i ? 0 : i),
          radius: 6,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: mark(i <= value),
          ),
        ),
    ],
  );
}

/// [children] in rows of [columns], [gap] apart both ways.
class DetailsGrid extends StatelessWidget {
  const DetailsGrid({
    required this.columns,
    required this.children,
    this.gap = 12,
    super.key,
  });

  final int columns;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: gap,
    children: [
      for (var i = 0; i < children.length; i += columns)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: gap,
          children: [
            for (var j = i; j < i + columns; j++)
              Expanded(
                child: j < children.length
                    ? children[j]
                    : const SizedBox.shrink(),
              ),
          ],
        ),
    ],
  );
}
