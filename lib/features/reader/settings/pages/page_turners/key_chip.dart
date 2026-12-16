import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/theme/encore_colors.dart';
import '../../../../../core/theme/encore_theme.dart';
import '../../../../../core/widgets/encore_widgets.dart';

/// A tappable chip on the Page turners page: a bound key (with ✕ when
/// [removable]), or an amber command such as Bind… or Change.
class KeyChip extends StatelessWidget {
  const KeyChip({
    required this.label,
    required this.onTap,
    this.amber = false,
    this.removable = false,
    this.icon,
    this.trailing,
    super.key,
  });

  final String label;

  /// Null: shown only (locked by Restrictions).
  final VoidCallback? onTap;
  final bool amber;
  final bool removable;

  /// Shown before [label], e.g. a face gesture's icon.
  final IconData? icon;

  /// Shown after [label]: the arrow of a chip that opens more.
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    final color = amber ? EncoreColors.amber : Colors.white;
    return SizedBox(
      height: 30,
      child: Tap(
        onTap: onTap,
        radius: 8,
        color: amber
            ? EncoreColors.amber.withValues(alpha: 0.14)
            : EncoreColors.fillRaised,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon case final i?) ...[
                AppIcon(i, size: 12, color: color),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    weight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              if (trailing case final i?) ...[
                const SizedBox(width: 6),
                AppIcon(i, size: 10, color: color, directional: true),
              ],
              if (removable) ...[
                const SizedBox(width: 6),
                AppIcon(TablerIcons.x, size: 10, color: EncoreColors.textMuted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A small read-only key label, like a key cap: "PgDn", "→"; a MIDI
/// message has a small keyboard before it.
class KeyCap extends StatelessWidget {
  const KeyCap(
    this.label, {
    this.faint = false,
    this.midi = false,
    this.large = false,
    super.key,
  }) : face = null;

  /// A face gesture: its [icon] in a round cap, named by a tooltip.
  const KeyCap.face(this.label, IconData icon, {super.key})
    : face = icon,
      faint = false,
      midi = false,
      large = false;

  final String label;

  /// A count ("+2") rather than a key.
  final bool faint;

  /// A MIDI message rather than a key.
  final bool midi;

  /// The press being shown, not one in a list.
  final bool large;

  final IconData? face;

  @override
  Widget build(BuildContext context) {
    final cap = Container(
      height: large ? 30 : 22,
      padding: EdgeInsets.symmetric(
        horizontal: large
            ? 11
            : face == null
            ? 7
            : 6,
      ),
      decoration: BoxDecoration(
        color: face == null
            ? (faint
                  ? EncoreColors.fillFaint
                  : large
                  ? EncoreColors.fillStrong
                  : EncoreColors.fillRaised)
            : EncoreColors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(face == null && !faint ? 6 : 11),
      ),
      child: face == null
          ? Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                if (midi)
                  AppIcon(
                    TablerIcons.piano,
                    size: large ? 14 : 11,
                    color: EncoreColors.textPrimary,
                  ),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: large ? TextSize.body : TextSize.caption,
                      weight: FontWeight.w600,
                      color: faint
                          ? EncoreColors.textMuted
                          : EncoreColors.textPrimary,
                    ),
                  ),
                ),
              ],
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 3,
              children: [
                const AppIcon(
                  TablerIcons.face_id,
                  size: 11,
                  color: EncoreColors.amber,
                ),
                AppIcon(face!, size: 11, color: EncoreColors.amber),
              ],
            ),
    );
    if (face == null) return cap;
    return Tooltip(
      message: label,
      child: Semantics(
        label: label,
        child: ExcludeSemantics(child: cap),
      ),
    );
  }
}
