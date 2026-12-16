import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';

/// One row of the Backup card: an icon, a label and a line under it, then
/// a switch ([toggle]), a choice's dot ([chosen]), or [trailing] and a
/// chevron when it opens something.
class BackupRow extends StatelessWidget {
  const BackupRow({
    required this.label,
    this.icon,
    this.tint,
    this.note = '',
    this.alert = false,
    this.trailing,
    this.toggle,
    this.chosen,
    this.opens = true,
    this.onTap,
    super.key,
  });

  final IconData? icon;

  /// The icon's color.
  final Color? tint;
  final String label;

  /// The line under [label]; none when empty.
  final String note;

  /// [note] tells of a problem.
  final bool alert;
  final Widget? trailing;
  final bool? toggle;
  final bool? chosen;

  /// Shows a chevron when it can be tapped.
  final bool opens;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final plain = toggle == null && chosen == null;
    final row = Tap(
      onTap: onTap,
      radius: 14,
      selected: chosen,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              if (icon case final icon?) ...[
                SizedBox(
                  width: 22,
                  child: AppIcon(
                    icon,
                    size: 15,
                    color: tint ?? EncoreColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: EncoreText.sans(size: TextSize.body)),
                    if (note.isNotEmpty)
                      Text(
                        note,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          color: alert
                              ? EncoreColors.rose
                              : EncoreColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ?trailing,
              if (toggle case final on?)
                EncoreSwitch(value: on, onTap: onTap, standalone: false)
              else if (chosen case final on?)
                Icon(
                  on ? TablerIcons.circle_dot : TablerIcons.circle,
                  size: 18,
                  color: on ? EncoreColors.amber : EncoreColors.iconFaint,
                )
              else if (onTap != null && opens) ...[
                const SizedBox(width: 8),
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 11,
                  color: EncoreColors.iconFaint,
                  directional: true,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (plain) return row;
    // It reads as one switch or choice: its label, on or off.
    return MergeSemantics(
      child: Semantics(
        toggled: toggle,
        inMutuallyExclusiveGroup: chosen == null ? null : true,
        checked: chosen,
        child: row,
      ),
    );
  }
}

/// Rows in a rounded box with dividers, without a heading.
class BackupBox extends StatelessWidget {
  const BackupBox({required this.rows, this.top = 12, super.key});

  final List<Widget> rows;

  /// The space above.
  final double top;

  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(top: top),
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
  );
}

/// A paragraph on a page of the Backup card.
class BackupText extends StatelessWidget {
  const BackupText(this.text, {this.color, this.top = 14, super.key});

  final String text;
  final Color? color;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(4, top, 4, 0),
    child: Text(
      text,
      style: EncoreText.sans(
        size: TextSize.callout,
        height: 1.45,
        color: color ?? EncoreColors.textSecondary,
      ),
    ),
  );
}

/// The buttons at the end of a page.
class BackupButtons extends StatelessWidget {
  const BackupButtons(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: children,
    ),
  );
}

Widget amberButton(String label, VoidCallback? onTap) =>
    AmberButton(label: label, onTap: onTap, height: 44, radius: 12);

Widget softButton(String label, VoidCallback? onTap) =>
    SoftButton(label: label, onTap: onTap, height: 44, radius: 12);

/// A spinner with a line under it.
class BackupWaiting extends StatelessWidget {
  const BackupWaiting(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Column(
      spacing: 16,
      children: [
        const CircularProgressIndicator(color: EncoreColors.amber),
        Semantics(
          liveRegion: true,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: TextSize.subhead),
          ),
        ),
      ],
    ),
  );
}

/// A button for what can't be taken back.
Widget roseButton(String label, VoidCallback onTap) => SizedBox(
  height: 44,
  child: Tap(
    onTap: onTap,
    radius: 12,
    color: EncoreColors.rose,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          style: EncoreText.sans(
            size: TextSize.body,
            weight: FontWeight.w600,
            color: EncoreColors.ink,
          ),
        ),
      ),
    ),
  ),
);

/// A quiet line that can be tapped.
class BackupLink extends StatelessWidget {
  const BackupLink(this.label, this.onTap, {super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 8,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      child: Text(
        label,
        style: EncoreText.sans(
          size: TextSize.callout,
          color: EncoreColors.amber,
        ),
      ),
    ),
  );
}
