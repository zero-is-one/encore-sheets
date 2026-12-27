import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/values/values_field.dart';
import 'details_field_menu.dart';
import 'details_property_parts.dart';

/// A list field of the Metadata popup (composers, genres, tags):
/// its [label] over a [ValuesField] suggesting the values the library
/// already uses ([vocab]) and, on a touchscreen, [hints].
class DetailsChips extends StatelessWidget {
  const DetailsChips({
    required this.label,
    required this.values,
    required this.onChanged,
    required this.now,
    this.vocab = const {},
    this.hints = const [],
    this.recentKey,
    this.accent = false,
    this.dotOf,
    this.onEdit,
    this.onDelete,
    this.single = false,
    this.splitCommas = false,
    super.key,
  });

  /// One value at most.
  final bool single;

  /// See [ValuesField.splitCommas].
  final bool splitCommas;

  /// In the ⋯ beside the label ([DetailsFieldMenu]), after Clear.
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  /// A colored dot before a value's chip (its category's color), or null.
  final Color? Function(String value)? dotOf;

  final String label;
  final List<String> values;
  final ValueChanged<List<String>> onChanged;

  /// The field's values as the library has them now; null once the score or
  /// the field is gone.
  final ValueGetter<List<String>?> now;
  final Map<String, int> vocab;
  final List<ValueHint> hints;
  final String? recentKey;
  final bool accent;

  /// Empties the field, with an Undo until something is put in it again.
  void _clear(BuildContext context) {
    onChanged(const []);
    showUndoToast(
      context,
      context.l10n.detailsFieldCleared(label),
      () => onChanged(values),
      until: (on: Library.shared, stale: () => now()?.isNotEmpty ?? true),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Row(
          children: [
            Expanded(child: DetailsFieldLabel(label)),
            DetailsFieldMenu(
              field: label,
              onClear: values.isEmpty ? null : () => _clear(context),
              onEdit: onEdit,
              onDelete: onDelete,
            ),
          ],
        ),
      ),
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
