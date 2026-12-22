import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../scan_models.dart';
import 'scan_photo.dart';

/// The page under review, large, with four draggable amber corner handles
/// joined by lines: the crop that perspective correction would flatten.
/// Outside the crop is dimmed. Rotation turns photo and handles together.
class CornerEditor extends StatelessWidget {
  const CornerEditor({required this.session, required this.page, super.key});

  final ScanSession session;
  final ScanPageBuilder page;

  @override
  Widget build(BuildContext context) {
    final p = session.selected;
    if (p == null) return const SizedBox.shrink();
    return Center(
      child: RotatedBox(
        quarterTurns: p.quarterTurns,
        child: AspectRatio(
          aspectRatio: p.aspect,
          child: LayoutBuilder(
            builder: (context, box) {
              final size = box.biggest;
              Offset px(Offset f) =>
                  Offset(f.dx * size.width, f.dy * size.height);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: ScanPhoto(
                      page: page(context, p.sourcePage),
                      real: session.real,
                      aspect: p.aspect,
                      filter: scanFilter(
                        contrast: session.contrast,
                        bw: session.blackAndWhite,
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _CropPainter([
                          for (final c in p.corners) px(c),
                        ]),
                      ),
                    ),
                  ),
                  for (final (i, c) in p.corners.indexed)
                    Positioned(
                      left: px(c).dx - 22,
                      top: px(c).dy - 22,
                      child: GestureDetector(
                        key: ValueKey('scan-corner-$i'),
                        behavior: HitTestBehavior.opaque,
                        onPanUpdate: (d) {
                          final now = px(p.corners[i]) + d.delta;
                          session.moveCorner(
                            i,
                            Offset(now.dx / size.width, now.dy / size.height),
                          );
                        },
                        child: const SizedBox.square(
                          dimension: 44,
                          child: Center(child: _Handle()),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      color: EncoreColors.amber,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2.5),
      boxShadow: const [BoxShadow(color: EncoreColors.shadow, blurRadius: 6)],
    ),
  );
}

class _CropPainter extends CustomPainter {
  const _CropPainter(this.corners);

  final List<Offset> corners;

  @override
  void paint(Canvas canvas, Size size) {
    final quad = Path()..addPolygon(corners, true);
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(quad, Offset.zero);
    canvas
      ..drawPath(outside, Paint()..color = const Color(0x8C000000))
      ..drawPath(
        quad,
        Paint()
          ..color = EncoreColors.amber
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
  }

  @override
  bool shouldRepaint(_CropPainter old) => old.corners != corners;
}
