import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A titled group of settings rows in a rounded box, with dividers.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({
    required this.title,
    required this.rows,
    this.note,
    super.key,
  });

  final String title;
  final List<Widget> rows;

  /// A short line under [title] explaining the group.
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(
              title,
              style: EncoreText.label(color: EncoreColors.white(0.45)),
            ),
          ),
          if (note case final note?)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                note,
                style: EncoreText.sans(
                  size: 13,
                  color: EncoreColors.white(0.6),
                ),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              color: EncoreColors.white(0.05),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (final (i, row) in rows.indexed) ...[
                  if (i > 0)
                    Divider(height: 1, color: EncoreColors.white(0.06)),
                  row,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One settings row: icon and label, then (by what's given) a switch
/// ([toggle]), a current [value] with ⌃⌄ to cycle it ([onCycle]) or a
/// chevron to another page ([opens]), or an action label ([action]).
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.icon,
    required this.label,
    this.toggle,
    this.onToggle,
    this.value,
    this.onCycle,
    this.opens = false,
    this.action,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool? toggle;
  final VoidCallback? onToggle;
  final String? value;
  final VoidCallback? onCycle;
  final bool opens;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final muted = EncoreText.sans(size: 13, color: EncoreColors.white(0.45));
    final tap = onTap ?? onCycle ?? onToggle;
    final row = SizedBox(
      height: 46,
      child: Tap(
        onTap: tap,
        radius: 14,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: AppIcon(icon, size: 15, color: EncoreColors.white(0.8)),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: EncoreText.sans(size: 14))),
              if (toggle case final on?)
                EncoreSwitch(value: on, onTap: tap, standalone: false)
              else ...[
                if (value case final v?) Text(v, style: muted),
                if (action case final a?)
                  Text(
                    a,
                    style: EncoreText.sans(size: 13, color: EncoreColors.amber),
                  ),
                if (onCycle != null) ...[
                  const SizedBox(width: 6),
                  AppIcon(
                    TablerIcons.selector,
                    size: 11,
                    color: EncoreColors.white(0.35),
                  ),
                ] else if (opens) ...[
                  const SizedBox(width: 6),
                  AppIcon(
                    TablerIcons.chevron_right,
                    size: 11,
                    color: EncoreColors.white(0.3),
                    directional: true,
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
    // A switch row reads as one switch: its label, on or off.
    if (toggle case final on?) {
      return MergeSemantics(
        child: Semantics(toggled: on, child: row),
      );
    }
    return row;
  }
}
