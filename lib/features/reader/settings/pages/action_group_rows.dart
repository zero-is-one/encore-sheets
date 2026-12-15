import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../app_prefs.dart';
import '../reader_action_groups.dart';

/// The rows of a settings list of [actions] (Page turners, MIDI): a
/// [row] each, those of a group under one line that shows or hides them
/// ([open], [onToggle]). The line is amber while closed over [highlighted].
List<Widget> groupedActionRows({
  required Iterable<ReaderAction> actions,
  required Set<ReaderActionGroup> open,
  required ValueChanged<ReaderActionGroup> onToggle,
  required Widget Function(ReaderAction) row,
  ReaderAction? highlighted,
}) => [
  for (final s in actionSections(actions, (a) => a.group))
    if (s.group case final group?) ...[
      _GroupRow(
        group: group,
        open: open.contains(group),
        highlighted: !open.contains(group) && s.actions.contains(highlighted),
        onTap: () => onToggle(group),
      ),
      if (open.contains(group))
        for (final a in s.actions)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 26),
            child: row(a),
          ),
    ] else
      for (final a in s.actions) row(a),
];

class _GroupRow extends StatelessWidget {
  const _GroupRow({
    required this.group,
    required this.open,
    required this.highlighted,
    required this.onTap,
  });

  final ReaderActionGroup group;
  final bool open;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = highlighted ? EncoreColors.amber : EncoreColors.textPrimary;
    return Semantics(
      expanded: open,
      child: SizedBox(
        height: 44,
        child: Tap(
          onTap: onTap,
          radius: 14,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                AppIcon(group.icon, size: 16, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    group.label(context.l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(size: TextSize.body, color: color),
                  ),
                ),
                const SizedBox(width: 8),
                AppIcon(
                  open ? TablerIcons.chevron_down : TablerIcons.chevron_right,
                  size: 11,
                  color: EncoreColors.iconFaint,
                  directional: !open,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
