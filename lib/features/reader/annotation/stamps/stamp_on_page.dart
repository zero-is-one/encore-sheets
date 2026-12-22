import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/ink_colors.dart';
import 'stamp_draft.dart';
import 'stamp_draw.dart';
import 'stamp_maker_parts.dart';
import 'stamp_studio_pad.dart';
import 'stamps.dart';

/// Design points between two staff lines: a staff is four spaces, as
/// high as a glyph stamp's font size at the palette's default size.
const _space = 9.0;

/// The stamp's id for the mf shown beside the user's stamp.
final _mf = const GlyphStamp('dynamicMF').id;

/// The stamp being made on a strip of staff at reading size (a pixel a
/// design point, about a page across a tablet), above the notes and
/// beside the app's own mf. Both are drawn at the stamps card's Size, as
/// they'll be placed.
class StampOnPage extends StatelessWidget {
  const StampOnPage({required this.draft, super.key});

  final StampDraft draft;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      MakerLabel(
        context.l10n.annotationStampOnPage,
        trailing: context.l10n.annotationStampReadingSize,
      ),
      ListenableBuilder(
        listenable: StampPrefs.shared,
        builder: (context, _) => LayoutBuilder(builder: _strip),
      ),
    ],
  );

  Widget _strip(BuildContext context, BoxConstraints box) {
    final d = draft;
    final width = box.maxWidth;
    final grow = StampPrefs.shared.size / StampPrefs.defaultSize;
    final ink = _size(d, grow);
    final top = math.max(44.0, (ink?.height ?? 0) + 18);
    final height = top + _space * 4 + 34;
    Widget? stamp;
    if (ink != null) {
      final rect = Rect.fromLTWH(
        (width * 0.55 - ink.width / 2).clamp(6, math.max(6, width - ink.width - 6)),
        top - 8 - ink.height,
        ink.width,
        ink.height,
      );
      stamp = Positioned.fromRect(rect: rect, child: _stamp(d, grow, ink));
    }
    return StampPaper(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _StaffPainter(
                top: top,
                mfAt: Offset(width * 0.2, top + _space * 4 + 16),
                mfSize: StampPrefs.shared.sizeFor(_mf),
              ),
            ),
          ),
          ?stamp,
        ],
      ),
    );
  }

  /// How big the stamp shows, in pixels; null with nothing to show.
  static Size? _size(StampDraft d, double grow) => switch (d.mode) {
    MakerMode.draw => switch (d.drawFit) {
      final f? => f.box.size * f.scale * grow,
      null => null,
    },
    MakerMode.text =>
      d.text.trim().isEmpty
          ? null
          : stampExtent(d.styled.id, d.textSize * grow),
    MakerMode.picture => switch (d.picture) {
      final p? => Size(
        d.pictureHeight * grow * p.aspect,
        d.pictureHeight * grow,
      ),
      null => null,
    },
  };

  static Widget _stamp(StampDraft d, double grow, Size ink) =>
      switch (d.mode) {
        MakerMode.draw => CustomPaint(
          painter: PadStrokesPainter(
            d.strokes,
            d.padScale,
            fit: d.drawFit!.scale * grow,
            shift: -d.drawFit!.box.topLeft * (d.drawFit!.scale * grow),
          ),
        ),
        MakerMode.text => CustomPaint(
          painter: _TextPainter(d.styled.id, d.textSize * grow),
        ),
        MakerMode.picture => Image.memory(
          d.picture!.png,
          width: ink.width,
          height: ink.height,
          fit: BoxFit.fill,
          color: d.inkOnly ? InkColors.black : null,
          colorBlendMode: BlendMode.srcIn,
          gaplessPlayback: true,
        ),
      };
}

/// A text stamp centred in its box.
class _TextPainter extends CustomPainter {
  _TextPainter(this.id, this.size);

  final String id;
  final double size;

  @override
  void paint(Canvas canvas, Size box) =>
      paintStamp(canvas, box.center(Offset.zero), id, size, InkColors.black);

  @override
  bool shouldRepaint(_TextPainter old) => old.id != id || old.size != size;
}

/// Five staff lines with its top at [top], quarter notes along it with a
/// bar line every four, and an mf under it at [mfAt].
class _StaffPainter extends CustomPainter {
  const _StaffPainter({
    required this.top,
    required this.mfAt,
    required this.mfSize,
  });

  final double top;
  final Offset mfAt;
  final double mfSize;

  /// Each note's place: half-spaces down from the top line.
  static const _steps = [5, 4, 3, 6, 7, 5, 4, 2, 3, 5, 6, 8, 4, 3, 2, 5];

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = EncoreColors.staffSample
      ..strokeWidth = 1;
    for (var i = 0; i < 5; i++) {
      final y = top + i * _space;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final ink = Paint()
      ..color = InkColors.black
      ..strokeWidth = 1.1;
    var x = 30.0;
    for (var n = 0; x < size.width - 14; n++) {
      final step = _steps[n % _steps.length];
      final y = top + step * _space / 2;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(-0.35)
        ..drawOval(
          Rect.fromCenter(center: Offset.zero, width: 11, height: 8),
          ink,
        )
        ..restore();
      final up = step >= 4;
      final sx = up ? x + 5.1 : x - 5.1;
      canvas.drawLine(
        Offset(sx, y),
        Offset(sx, up ? y - _space * 3.4 : y + _space * 3.4),
        ink,
      );
      x += 40;
      if (n % 4 == 3) {
        canvas.drawLine(
          Offset(x - 19, top),
          Offset(x - 19, top + _space * 4),
          ink..strokeWidth = 1.2,
        );
        ink.strokeWidth = 1.1;
        x += 6;
      }
    }
    paintStamp(canvas, mfAt, _mf, mfSize, InkColors.black);
  }

  @override
  bool shouldRepaint(_StaffPainter old) =>
      old.top != top || old.mfAt != mfAt || old.mfSize != mfSize;
}
