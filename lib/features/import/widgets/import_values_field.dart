import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/values/values_field.dart';

/// A labelled field of picked [values] in Import options: its icon and
/// [label] over a [ValuesField] suggesting the values the library already
/// uses ([vocab]: value → how many scores) and, on a touchscreen,
/// [hints]. With [onlySuggestions] only values of [vocab] can be picked;
/// [single] keeps one value at most (a new one replaces it).
class ImportValuesField extends StatelessWidget {
  const ImportValuesField({
    required this.icon,
    required this.label,
    required this.values,
    required this.vocab,
    required this.onChanged,
    this.hints = const [],
    this.recentKey,
    this.onlySuggestions = false,
    this.single = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final List<String> values;
  final Map<String, int> vocab;
  final ValueChanged<List<String>> onChanged;
  final List<ValueHint> hints;
  final String? recentKey;
  final bool onlySuggestions;
  final bool single;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          spacing: 12,
          children: [
            SizedBox(
              width: 22,
              child: AppIcon(icon, size: 15, color: EncoreColors.white(0.8)),
            ),
            Text(label, style: EncoreText.sans(size: 14)),
          ],
        ),
        ValuesField.list(
          label: label,
          values: values,
          vocab: vocab,
          hints: hints,
          recentKey: recentKey,
          only: onlySuggestions,
          single: single,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}
