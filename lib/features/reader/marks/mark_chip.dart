import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// An on-page button: a coloured chip with an icon and label, [scale]
/// times its usual size. It shows pressed while a finger is on it and
/// runs [onTap] when the finger lifts; [flash] (a count) going up makes it
/// glow for a moment (a pedal ran it).
class MarkChip extends StatefulWidget {
  const MarkChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.scale,
    required this.onTap,
    this.onLongPress,
    this.selected = false,
    this.dashed = false,
    this.flash = 0,
    super.key,
  });

  final IconData icon;
  final String label;
  final Color color;
  final double scale;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool dashed;
  final int flash;

  @override
  State<MarkChip> createState() => _MarkChipState();
}

class _MarkChipState extends State<MarkChip>
    with SingleTickerProviderStateMixin {
  bool _down = false;
  late final _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didUpdateWidget(MarkChip old) {
    super.didUpdateWidget(old);
    // Back to 0 when another mark's turn comes.
    if (widget.flash != old.flash && widget.flash != 0) {
      unawaited(_flash.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final s = w.scale;
    final ink = Color.lerp(w.color, Colors.black, 0.45)!;
    return GestureDetector(
      onTapDown: (_) => _press(true),
      onTapUp: (_) => _press(false),
      onTapCancel: () => _press(false),
      onTap: w.onTap,
      onLongPress: w.onLongPress,
      child: AnimatedBuilder(
        animation: _flash,
        builder: (context, child) {
          final glow = _flash.isAnimating ? 1 - _flash.value : 0.0;
          return AnimatedScale(
            scale: _down ? 0.94 : 1,
            duration: const Duration(milliseconds: 80),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 9 * s, vertical: 5 * s),
              decoration: BoxDecoration(
                color: w.color.withValues(
                  alpha: (_down ? 0.4 : 0.16) + 0.6 * glow,
                ),
                borderRadius: BorderRadius.circular(8 * s),
                border: Border.all(
                  color: w.selected ? EncoreColors.ink : w.color,
                  width: w.selected ? 2.5 : (w.dashed ? 1.5 : 1),
                ),
                boxShadow: w.selected || glow > 0
                    ? [
                        BoxShadow(
                          color: w.color.withValues(alpha: 0.6),
                          blurRadius: 8 + 10 * glow,
                        ),
                      ]
                    : null,
              ),
              child: child,
            ),
          );
        },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(w.icon, size: 11 * s, color: ink),
            SizedBox(width: 5 * s),
            Text(
              w.label,
              style: EncoreText.sans(
                size: 12 * s,
                weight: FontWeight.w600,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
