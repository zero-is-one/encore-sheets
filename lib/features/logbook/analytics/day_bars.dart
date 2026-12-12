import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../logbook_math.dart';

/// Bar per day for the analytics period. Tap or drag across it to pick a
/// day; the [selected] bar is solid amber, the others lighter. Month names
/// sit under the first day of each month.
class DayBars extends StatelessWidget {
  const DayBars({
    required this.days,
    required this.values,
    required this.selected,
    required this.onSelect,
    required this.maxLabel,
    this.height = 150,
    super.key,
  });

  final List<DateTime> days;
  final List<int> values;
  final int? selected;
  final ValueChanged<int> onSelect;

  /// Label for the top of the scale ("1h 20m").
  final String Function(int max) maxLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final top = values.fold(0, max);
    return LayoutBuilder(
      builder: (context, c) {
        void pick(double x) => onSelect(
          (x / c.maxWidth * values.length).floor().clamp(0, values.length - 1),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              top == 0 ? '' : maxLabel(top),
              style: EncoreText.sans(
                size: TextSize.caption,
                color: EncoreColors.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => pick(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => pick(d.localPosition.dx),
              child: CustomPaint(
                size: Size(c.maxWidth, height),
                painter: _BarsPainter(values, top, selected),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 14,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final (i, d) in days.indexed)
                    if (d.day == 1 || i == 0)
                      Positioned(
                        left: i / values.length * c.maxWidth,
                        child: Text(
                          i == 0 && d.day != 1
                              ? formatShortDay(l10n, d)
                              : formatShortMonth(l10n, d),
                          style: EncoreText.sans(
                            size: TextSize.caption,
                            color: EncoreColors.textMuted,
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.values, this.top, this.selected);

  final List<int> values;
  final int top;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = EncoreColors.fill
      ..strokeWidth = 1;
    for (final f in [0.0, 0.5, 1.0]) {
      final y = size.height * f;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final slot = size.width / values.length;
    final gap = slot > 6 ? 2.0 : 1.0;
    for (final (i, v) in values.indexed) {
      final h = top == 0 ? 0.0 : v / top * size.height;
      final isSelected = i == selected;
      final paint = Paint()
        ..color = isSelected
            ? EncoreColors.amber
            : EncoreColors.amber.withValues(
                alpha: selected == null ? 0.7 : 0.4,
              );
      final rect = Rect.fromLTWH(
        i * slot + gap / 2,
        size.height - max(h, v == 0 ? 0 : 2),
        slot - gap,
        max(h, v == 0 ? 0 : 2),
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.circular(2),
          topRight: const Radius.circular(2),
        ),
        paint,
      );
      if (isSelected) {
        canvas.drawLine(
          Offset(rect.center.dx, 0),
          Offset(rect.center.dx, size.height - h),
          Paint()
            ..color = EncoreColors.amber.withValues(alpha: 0.35)
            ..strokeWidth = 1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.values != values || old.top != top || old.selected != selected;
}
