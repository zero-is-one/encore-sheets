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

/// On a phone, in place of the tiles: one card with a full-width row for
/// each of [children].
class DetailsRows extends StatelessWidget {
  const DetailsRows({required this.children, super.key});

  final List<DetailsRow> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: EncoreColors.fillFaint,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in children.indexed) ...[
          if (i > 0) Divider(height: 1, color: EncoreColors.divider),
          row,
        ],
      ],
    ),
  );
}

/// A row of [DetailsRows]: the label, then its value at the end. [wide]
/// gives the value (a text) half the row; else it's as wide as it is.
class DetailsRow extends StatelessWidget {
  const DetailsRow({
    required this.label,
    required this.child,
    this.wide = false,
    super.key,
  });

  final String label;
  final Widget child;
  final bool wide;

  /// Around a value that's a text, so all of the row's height takes taps.
  static const valuePadding = EdgeInsets.symmetric(vertical: 13);

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(start: 14, end: wide ? 14 : 9),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(label, style: EncoreText.sans(size: TextSize.body)),
            ),
          ),
          if (wide) Expanded(child: child) else child,
        ],
      ),
    ),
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
    this.markPadding = const EdgeInsets.all(4),
    super.key,
  });

  final int value;
  final int max;
  final ValueChanged<int> onChanged;
  final Widget Function(bool on) mark;

  /// Around each mark; it takes taps too.
  final EdgeInsets markPadding;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= max; i++)
        Tap(
          onTap: () => onChanged(value == i ? 0 : i),
          radius: 6,
          child: Padding(padding: markPadding, child: mark(i <= value)),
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
