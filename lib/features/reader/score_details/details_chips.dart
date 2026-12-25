import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/values/values_field.dart';
import 'details_property_parts.dart';

/// A list field of the Metadata popup (composers, genres, tags):
/// its [label] over a [ValuesField] suggesting the values the library
/// already uses ([vocab]) and, on a touchscreen, [hints].
class DetailsChips extends StatelessWidget {
  const DetailsChips({
    required this.label,
    required this.values,
    required this.onChanged,
    this.vocab = const {},
    this.hints = const [],
    this.recentKey,
    this.accent = false,
    this.dotOf,
    this.trailing,
    this.single = false,
    this.splitCommas = false,
    super.key,
  });

  /// One value at most.
  final bool single;

  /// See [ValuesField.splitCommas].
  final bool splitCommas;

  /// At the end of the label's line (Categories: Edit categories…).
  final Widget? trailing;

  /// A colored dot before a value's chip (its category's color), or null.
  final Color? Function(String value)? dotOf;

  final String label;
  final List<String> values;
  final ValueChanged<List<String>> onChanged;
  final Map<String, int> vocab;
  final List<ValueHint> hints;
  final String? recentKey;
  final bool accent;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      if (trailing case final t?)
        Row(
          children: [
            Expanded(child: DetailsFieldLabel(label)),
            t,
          ],
        )
      else
        DetailsFieldLabel(label),
      ValuesField.list(
        label: label,
        values: values,
        vocab: vocab,
        hints: hints,
        recentKey: recentKey,
        accent: accent,
        dotOf: dotOf,
        single: single,
        splitCommas: splitCommas,
        onChanged: onChanged,
      ),
    ],
  );
}
