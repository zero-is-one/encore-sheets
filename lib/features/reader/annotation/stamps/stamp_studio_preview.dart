import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/theme/ink_colors.dart';
import 'stamp_draft.dart';
import 'stamp_maker_parts.dart';
import 'stamp_studio_pad.dart';

/// The stamp being made, small, medium and large, each on a scrap of
/// staff so its size can be judged against the music.
class StudioPreview extends StatelessWidget {
  const StudioPreview({required this.draft, super.key});

  final StampDraft draft;

  /// How tall the stamp shows in each box, in pixels.
  static const heights = [12.0, 20.0, 30.0];

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 64,
        child: Text(
          context.l10n.annotationStudioPreview.toUpperCase(),
          style: EncoreText.sans(
            size: TextSize.caption,
            weight: FontWeight.w600,
            color: EncoreColors.textTertiary,
          ).copyWith(letterSpacing: 0.5),
        ),
      ),
      for (final (i, h) in heights.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 52,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: EncoreColors.paperWhite,
              borderRadius: BorderRadius.circular(10),
            ),
            child: CustomPaint(
              painter: const _StaffPainter(),
              child: _stamp(h),
            ),
          ),
        ),
      ],
    ],
  );

  Widget _stamp(double h) {
    final d = draft;
    return switch (d.mode) {
      MakerMode.text =>
        d.text.trim().isEmpty
            ? const SizedBox.expand()
            : StampIdPreview(id: d.styled.id, size: h),
      MakerMode.picture => Center(
        child: switch (d.picture) {
          final p? => Image.memory(
            p.png,
            height: h,
            color: d.inkOnly ? InkColors.black : null,
          ),
          null => const SizedBox.shrink(),
        },
      ),
      MakerMode.draw => LayoutBuilder(
        builder: (context, box) {
          final pts = [for (final s in d.strokes) ...s.points];
          if (pts.isEmpty) return const SizedBox.expand();
          var r = Rect.fromPoints(pts.first, pts.first);
          for (final p in pts) {
            r = r.expandToInclude(Rect.fromPoints(p, p));
          }
          r = r.inflate(d.penWidth * d.padScale / 2);
          final fit = [
            h / r.height,
            (box.maxWidth - 8) / r.width,
          ].reduce((a, b) => a < b ? a : b);
          final mid = box.biggest.center(Offset.zero);
          return CustomPaint(
            size: box.biggest,
            painter: PadStrokesPainter(
              d.strokes,
              d.padScale,
              fit: fit,
              shift: mid - r.center * fit,
            ),
          );
        },
      ),
    };
  }
}

/// Five staff lines across the middle of the box.
class _StaffPainter extends CustomPainter {
  const _StaffPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0xFFB9B9BE)
      ..strokeWidth = 1;
    final top = size.height / 2 - 12;
    for (var i = 0; i < 5; i++) {
      final y = top + i * 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
  }

  @override
  bool shouldRepaint(_StaffPainter old) => false;
}
