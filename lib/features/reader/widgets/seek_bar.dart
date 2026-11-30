import 'dart:ui' as ui;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import 'seek_preview.dart';

/// Bottom seek bar: page count, dotted track with page ticks and a knob.
/// Dragging shows a page preview with its bookmark name; releasing jumps.
class SeekBar extends StatefulWidget {
  const SeekBar({
    required this.document,
    required this.page,
    required this.twoUp,
    required this.paper,
    required this.onSeek,
    super.key,
  });

  final PdfDocument document;
  final int page;
  final bool twoUp;
  final Paper paper;
  final ValueChanged<int> onSeek;

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _drag; // 0..1 while dragging

  int get _count => widget.document.pages.length;

  int _indexAt(double f) {
    var i = (f * (_count - 1)).round();
    if (widget.twoUp) i -= i % 2;
    return i;
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.twoUp
        ? '${widget.page + 1}–${(widget.page + 2).clamp(1, _count)}'
        : '${widget.page + 1}';
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 768),
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          clipBehavior: Clip.none,
          children: [_bar(label), if (_drag != null) _preview(box.maxWidth)],
        ),
      ),
    );
  }

  /// Positions the drag preview above the knob. The track starts after the
  /// left padding, page label and gap (20 + 52 + 16) and ends before the gap,
  /// bookmark button and right padding (16 + 36 + 6).
  Widget _preview(double barWidth) {
    const trackLeft = 20.0 + 52 + 16;
    final trackWidth = barWidth - trackLeft - 16 - 36 - 6;
    final f = _drag!;
    return Positioned(
      left: trackLeft + (f * trackWidth).clamp(40, trackWidth - 40) - 80,
      bottom: 44,
      child: IgnorePointer(
        child: SeekPreview(
          document: widget.document,
          index: _indexAt(f),
          count: _count,
          twoUp: widget.twoUp,
          paper: widget.paper,
        ),
      ),
    );
  }

  Widget _bar(String label) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          height: 48,
          padding: const EdgeInsets.only(left: 20, right: 6),
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: EncoreColors.white(0.1)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                child: Text.rich(
                  TextSpan(
                    text: label,
                    style: EncoreText.sans(size: 12, weight: FontWeight.w600),
                    children: [
                      TextSpan(
                        text: ' / $_count',
                        style: EncoreText.sans(
                          size: 12,
                          color: EncoreColors.white(0.45),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(child: _track()),
              const SizedBox(width: 16),
              const RoundIconButton(
                icon: FontAwesomeIcons.solidBookmark,
                size: 36,
                iconSize: 14,
                background: Colors.transparent,
                foreground: EncoreColors.amber,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _track() {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final pos = _drag ?? (_count <= 1 ? 0.0 : widget.page / (_count - 1));
        void update(double x) =>
            setState(() => _drag = (x / w).clamp(0.0, 1.0));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) => update(d.localPosition.dx),
          onHorizontalDragUpdate: (d) => update(d.localPosition.dx),
          onHorizontalDragEnd: (_) => _finish(),
          onTapDown: (d) => update(d.localPosition.dx),
          onTapUp: (_) => _finish(),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _DotsPainter(fraction: pos, ticks: _count),
                ),
              ),
              Positioned(
                left: pos * w - 12,
                child: AnimatedScale(
                  scale: _drag != null ? 1.3 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: EncoreColors.white(0.15),
                        width: 4,
                        strokeAlign: BorderSide.strokeAlignOutside,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x8C000000),
                          blurRadius: 12,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _finish() {
    final f = _drag;
    if (f == null) return;
    setState(() => _drag = null);
    widget.onSeek(_indexAt(f));
  }
}

/// Dotted track (dim), dotted fill up to the knob (white) and page ticks.
class _DotsPainter extends CustomPainter {
  _DotsPainter({required this.fraction, required this.ticks});

  final double fraction;
  final int ticks;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final dim = Paint()..color = EncoreColors.white(0.32);
    final lit = Paint()..color = Colors.white;
    final fillTo = fraction * size.width;
    for (var x = 4.0; x < size.width; x += 8) {
      canvas.drawCircle(Offset(x, y), 1.3, x <= fillTo ? lit : dim);
    }
    if (ticks < 2) return;
    final ring = Paint()..color = EncoreColors.ink;
    for (var i = 0; i < ticks; i++) {
      final x = i / (ticks - 1) * size.width;
      canvas
        ..drawCircle(Offset(x, y), 6, ring)
        ..drawCircle(
          Offset(x, y),
          4,
          x <= fillTo + 0.5 ? lit : (Paint()..color = EncoreColors.white(0.6)),
        );
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) =>
      old.fraction != fraction || old.ticks != ticks;
}
