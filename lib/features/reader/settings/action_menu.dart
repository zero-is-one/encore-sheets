import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'action_menu_group.dart';
import 'reader_action_groups.dart';

/// Tapping [child] opens a menu of Nothing and each of [options]; [onPick]
/// gets the choice (null: Nothing). Options that [groupOf] puts in a group
/// sit under one line that opens to show them; the group of [value] starts
/// open.
class ActionMenu<T extends Object> extends StatelessWidget {
  const ActionMenu({
    required this.value,
    required this.options,
    required this.label,
    required this.tooltip,
    required this.onPick,
    required this.child,
    this.groupOf,
    super.key,
  });

  final T? value;
  final List<T> options;
  final String Function(T) label;
  final ReaderActionGroup? Function(T)? groupOf;
  final String tooltip;
  final ValueChanged<T?> onPick;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // A menu can't pick null (that's a dismissal), so items carry their
    // place in [options], and -1 for Nothing.
    PopupMenuItem<int> item(T? option, {bool grouped = false}) => PopupMenuItem(
      value: option == null ? -1 : options.indexOf(option),
      height: 40,
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: grouped ? 26 : 0),
        child: Text(
          option == null ? l10n.faceDoesNothing : label(option),
          style: EncoreText.sans(
            size: TextSize.callout,
            color: option == value ? EncoreColors.amber : Colors.white,
          ),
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
        item(null),
        for (final s in actionSections(options, groupOf))
          if (s.group case final group?)
            ActionMenuGroup(
              group: group,
              picked: s.actions.contains(value),
              items: [for (final a in s.actions) item(a, grouped: true)],
            )
          else
            for (final a in s.actions) item(a),
      ],
      child: child,
    );
  }
}
