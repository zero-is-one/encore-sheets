import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/theme/encore_colors.dart';
import '../../../../face/face_actions.dart';
import '../../app_prefs.dart';
import '../../reader_action_groups.dart';
import 'key_chip.dart';

/// Every reader action as a chip to pick, the [selected] one amber. A
/// group is one chip with an arrow; tapping it shows the group's chips in
/// a box of their own below. The group of [selected] starts open.
class ActionChips extends StatefulWidget {
  const ActionChips({required this.selected, required this.onPick, super.key});

  final ReaderAction? selected;
  final ValueChanged<ReaderAction> onPick;

  @override
  State<ActionChips> createState() => _ActionChipsState();
}

class _ActionChipsState extends State<ActionChips> {
  late ReaderActionGroup? _open = widget.selected?.group;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sections = actionSections(offeredReaderActions, (a) => a.group);
    Widget chip(ReaderAction a) => KeyChip(
      label: a.label(l10n),
      amber: a == widget.selected,
      onTap: () => widget.onPick(a),
    );
    Widget wrap(List<Widget> chips) => Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: chips,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        wrap([
          for (final s in sections)
            if (s.group case final g?)
              Semantics(
                expanded: g == _open,
                child: KeyChip(
                  label: g.label(l10n),
                  icon: g.icon,
                  trailing: g == _open
                      ? TablerIcons.chevron_down
                      : TablerIcons.chevron_right,
                  amber: s.actions.contains(widget.selected),
                  onTap: () => setState(() => _open = g == _open ? null : g),
                ),
              )
            else
              for (final a in s.actions) chip(a),
        ]),
        for (final s in sections)
          if (s.group != null && s.group == _open)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: EncoreColors.fill,
                borderRadius: BorderRadius.circular(12),
              ),
              child: wrap([for (final a in s.actions) chip(a)]),
            ),
      ],
    );
  }
}
