import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// Tapping [child] opens a menu of Nothing and each of [options]; [onPick]
/// gets the choice (null: Nothing).
class ActionMenu<T extends Object> extends StatelessWidget {
  const ActionMenu({
    required this.value,
    required this.options,
    required this.label,
    required this.tooltip,
    required this.onPick,
    required this.child,
    super.key,
  });

  final T? value;
  final List<T> options;
  final String Function(T) label;
  final String tooltip;
  final ValueChanged<T?> onPick;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // A menu can't pick null (that's a dismissal), so items carry their
    // place in [options], and -1 for Nothing.
    PopupMenuItem<int> item(int i, T? option) => PopupMenuItem(
      value: i,
      height: 40,
      child: Text(
        option == null ? l10n.faceDoesNothing : label(option),
        style: EncoreText.sans(
          size: TextSize.callout,
          color: option == value ? EncoreColors.amber : Colors.white,
        ),
      ),
    );
    return PopupMenuButton<int>(
      tooltip: tooltip,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.border),
      ),
      onSelected: (i) => onPick(i < 0 ? null : options[i]),
      itemBuilder: (_) => [
        item(-1, null),
        for (final (i, option) in options.indexed) item(i, option),
      ],
      child: child,
    );
  }
}
