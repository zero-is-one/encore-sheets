import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../reader_gestures.dart';
import '../action_menu.dart';
import '../reader_action_groups.dart';

/// Settings › Gestures: one [gesture] and what it does; tapping the row
/// opens the menu of [options].
class GestureActionRow<T extends Object> extends StatelessWidget {
  const GestureActionRow({
    required this.gesture,
    required this.action,
    required this.options,
    required this.label,
    required this.onPick,
    this.groupOf,
    super.key,
  });

  final ReaderGesture gesture;
  final T? action;
  final List<T> options;
  final String Function(T) label;
  final ValueChanged<T?> onPick;

  /// The group an option sits in, in the menu.
  final ReaderActionGroup? Function(T)? groupOf;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ActionMenu<T>(
      value: action,
      options: options,
      label: label,
      groupOf: groupOf,
      tooltip: gesture.label(l10n),
      onPick: onPick,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: AppIcon(
                  gesture.icon,
                  size: 15,
                  color: EncoreColors.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  gesture.label(l10n),
                  style: EncoreText.sans(size: TextSize.body),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  switch (action) {
                    final a? => label(a),
                    null => l10n.faceDoesNothing,
                  },
                  textAlign: TextAlign.end,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              AppIcon(
                TablerIcons.selector,
                size: 11,
                color: EncoreColors.iconFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
