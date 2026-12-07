import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'tool_settings.dart';

const _red = Color(0xFFEF5B4B);
const _blue = Color(0xFF7AA2FF);

/// The eraser's three ways of erasing as tiles, each with a small picture
/// of what it does; [selected] is lit amber.
class EraseModeTiles extends StatelessWidget {
  const EraseModeTiles({
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final EraseMode selected;
  final ValueChanged<EraseMode> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        for (final (i, m) in EraseMode.values.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _Tile(
              label: m.label(l10n),
              mode: m,
              on: m == selected,
              onTap: () => onSelect(m),
            ),
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.mode,
    required this.on,
    required this.onTap,
  });

  final String label;
  final EraseMode mode;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: on,
    button: true,
    label: label,
    excludeSemantics: true,
    child: Tap(
      onTap: onTap,
      radius: 10,
      color: on
          ? EncoreColors.amber.withValues(alpha: 0.12)
          : EncoreColors.white(0.07),
      border: Border.all(
        color: on ? EncoreColors.amber : Colors.transparent,
        width: 2,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
        child: Column(
          children: [
            CustomPaint(
              size: const Size(60, 40),
              painter: _ModePicture(mode),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: 12,
                weight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A 60×40 picture of [mode]: a scribble rubbed through, a dashed box
/// round two marks, or a finger tapping a slur.
class _ModePicture extends CustomPainter {
  const _ModePicture(this.mode);

  final EraseMode mode;

  @override
  void paint(Canvas canvas, Size size) {
    Paint line(Color c, double w) => Paint()
      ..color = c
      ..strokeWidth = w
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    switch (mode) {
      case EraseMode.drag:
        canvas
          ..drawPath(
            Path()
              ..moveTo(6, 30)
              ..cubicTo(16, 8, 24, 34, 32, 16)
              ..cubicTo(38, 2, 46, 24, 54, 10),
            line(_red, 3),
          )
          ..drawLine(
            const Offset(26, 6),
            const Offset(36, 34),
            line(EncoreColors.amber.withValues(alpha: 0.55), 10),
          );
      case EraseMode.box:
        canvas
          ..drawCircle(const Offset(20, 20), 7, line(_red, 2.5))
          ..drawLine(const Offset(36, 26), const Offset(48, 14), line(_blue, 2.5));
        final box = Path()
          ..addRRect(
            RRect.fromLTRBR(8, 6, 52, 34, const Radius.circular(3)),
          );
        final dash = line(Colors.white, 1.5)..strokeCap = StrokeCap.butt;
        for (final m in box.computeMetrics()) {
          for (var d = 0.0; d < m.length; d += 7) {
            canvas.drawPath(m.extractPath(d, d + 4), dash);
          }
        }
      case EraseMode.tap:
        canvas
          ..drawPath(
            Path()
              ..moveTo(10, 28)
              ..quadraticBezierTo(23, 6, 36, 28),
            line(_blue, 3),
          )
          ..drawCircle(const Offset(40, 16), 9, line(Colors.white, 1.5))
          ..drawCircle(const Offset(40, 16), 3, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_ModePicture old) => old.mode != mode;
}

/// The eraser's sizes as dots that grow; [selected] is ringed amber.
class EraserSizeDots extends StatelessWidget {
  const EraserSizeDots({
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final EraserSize selected;
  final ValueChanged<EraserSize> onSelect;

  static const _dots = [8.0, 14.0, 22.0, 30.0];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        for (final (i, s) in EraserSize.values.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Semantics(
            selected: s == selected,
            button: true,
            label: s.label(l10n),
            excludeSemantics: true,
            child: Tooltip(
              message: s.label(l10n),
              child: SizedBox.square(
                dimension: 44,
                child: Tap(
                  onTap: () => onSelect(s),
                  radius: 22,
                  color: s == selected
                      ? EncoreColors.amber.withValues(alpha: 0.12)
                      : EncoreColors.white(0.07),
                  border: s == selected
                      ? Border.all(color: EncoreColors.amber, width: 2)
                      : null,
                  child: Center(
                    child: Container(
                      width: _dots[i],
                      height: _dots[i],
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
