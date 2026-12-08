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
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final bool amber;
  final bool removable;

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
            : EncoreColors.white(0.08),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: EncoreText.sans(
                  size: 12.5,
                  weight: FontWeight.w500,
                  color: color,
                ),
              ),
              if (removable) ...[
                const SizedBox(width: 6),
                AppIcon(
                  TablerIcons.x,
                  size: 10,
                  color: EncoreColors.white(0.5),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A small read-only key label, like a key cap: "PgDn", "→".
class KeyCap extends StatelessWidget {
  const KeyCap(this.label, {this.faint = false, super.key});

  final String label;

  /// A count ("+2") rather than a key.
  final bool faint;

  @override
  Widget build(BuildContext context) => Container(
    height: 22,
    padding: const EdgeInsets.symmetric(horizontal: 7),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: EncoreColors.white(faint ? 0.04 : 0.08),
      borderRadius: BorderRadius.circular(faint ? 11 : 6),
    ),
    child: Text(
      label,
      style: EncoreText.sans(
        size: 11.5,
        weight: FontWeight.w600,
        color: EncoreColors.white(faint ? 0.45 : 0.9),
      ),
    ),
  );
}
