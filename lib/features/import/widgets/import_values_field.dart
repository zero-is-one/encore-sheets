import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/values/values_field.dart';

/// A labelled field of picked [values] in Import options: its icon and
/// [label] on one line beside a [ValuesField] suggesting the values the library already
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
    this.splitCommas = false,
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

  /// See [ValuesField.splitCommas].
  final bool splitCommas;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 10, 7),
    // One line, like a settings row: the label, then the picked values
    // (wrapping onto more lines only when there are many).
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        SizedBox(
          width: 22,
          height: 32,
          child: Center(
            child: AppIcon(icon, size: 15, color: EncoreColors.textPrimary),
          ),
        ),
        SizedBox(
          width: 92,
          height: 32,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
        ),
        Expanded(
          child: ValuesField.list(
            label: label,
            values: values,
            vocab: vocab,
            hints: hints,
            recentKey: recentKey,
            only: onlySuggestions,
            single: single,
            splitCommas: splitCommas,
            onChanged: onChanged,
          ),
        ),
      ],
    ),
  );
}
