import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/choice_menu.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A titled group of settings rows in a rounded box, with dividers.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({required this.rows, this.title, this.note, super.key});

  /// Null where a header above already says it.
  final String? title;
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
          if (title case final title?)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(title, style: EncoreText.label()),
            ),
          if (note case final note?)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                note,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.textTertiary,
                ),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              color: EncoreColors.fill,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (final (i, row) in rows.indexed) ...[
                  if (i > 0) Divider(height: 1, color: EncoreColors.divider),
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
/// ([toggle]), a current [value] with ⌃⌄ that opens a menu of [choices] or a
/// chevron to another page ([opens]), or an action label ([action]). On a
/// phone it grows with a label that takes several lines.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    required this.icon,
    required this.label,
    this.toggle,
    this.onToggle,
    this.value,
    this.valueBelow = false,
    this.choices,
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

  /// On a phone, a long [value] goes under the label, not beside it.
  final bool valueBelow;

  /// What the row's menu offers, in order.
  final List<MenuChoice>? choices;
  final bool opens;
  final String? action;
  final VoidCallback? onTap;

  /// Opens the menu of [choices] under the row.
  Future<void> _choose(BuildContext context) async {
    final picked = await showChoiceMenu(
      context,
      title: label,
      choices: choices!,
    );
    // Its page may have closed under the menu.
    if (context.mounted) picked?.onPick();
  }

  @override
  Widget build(BuildContext context) {
    final muted = EncoreText.sans(
      size: TextSize.callout,
      color: EncoreColors.textMuted,
    );
    final tap = onTap ?? (choices == null ? onToggle : () => _choose(context));
    final phone = PhoneScreen.either(context);
    final below = phone && valueBelow ? value : null;
    final row = ConstrainedBox(
      constraints: phone
          ? const BoxConstraints(minHeight: 46)
          : const BoxConstraints.tightFor(height: 46),
      child: Tap(
        onTap: tap,
        radius: 14,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: phone ? 6 : 0,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 22,
                child: AppIcon(icon, size: 15, color: EncoreColors.textPrimary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: EncoreText.sans(size: TextSize.body)),
                    if (below != null) Text(below, style: muted),
                  ],
                ),
              ),
              if (toggle case final on?)
                EncoreSwitch(value: on, onTap: tap, standalone: false)
              else ...[
                if (value case final v? when below == null)
                  Text(v, style: muted),
                if (action case final a?)
                  Text(
                    a,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.amber,
                    ),
                  ),
                if (choices != null) ...[
                  const SizedBox(width: 6),
                  AppIcon(
                    TablerIcons.selector,
                    size: 11,
                    color: EncoreColors.iconFaint,
                  ),
                ] else if (opens) ...[
                  const SizedBox(width: 6),
                  AppIcon(
                    TablerIcons.chevron_right,
                    size: 11,
                    color: EncoreColors.iconFaint,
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
    // A menu row reads as one button: its label and current value.
    if (choices != null) {
      return MergeSemantics(child: Semantics(button: true, child: row));
    }
    return row;
  }
}
