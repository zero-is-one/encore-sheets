import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../templates.dart';
import '../own_papers.dart';
import '../paper.dart';

/// The first page of [paper], on an A4 sheet as large as there is room.
class PaperPicture extends StatelessWidget {
  const PaperPicture(this.paper, {super.key});

  final Paper paper;

  static final aspect = paperPage.width / paperPage.height;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: aspect,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(3),
        boxShadow: const [
          BoxShadow(
            color: EncoreColors.shadowSoft,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: switch (paper) {
          BuiltInPaper(:final template) => CustomPaint(
            painter: _TemplatePainter(template),
            size: Size.infinite,
          ),
          final OwnPaper p => _OwnPicture(p),
        },
      ),
    ),
  );
}

class _TemplatePainter extends CustomPainter {
  const _TemplatePainter(this.template);

  final ScoreTemplate template;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / paperPage.width;
    // Lines stay at least half a point wide, paler where that's thicker
    // than the paper's own.
    final paint = Paint()
      ..color = Color.fromRGBO(66, 66, 66, k < 0.4 ? 0.6 : 1);
    canvas.translate(paperArea.left * k, paperArea.top * k);
    for (final l in paperLines(template, first: true)) {
      paint.strokeWidth = (l.width * k).clamp(0.5, 2);
      canvas.drawLine(Offset(l.x1, l.y1) * k, Offset(l.x2, l.y2) * k, paint);
    }
  }

  @override
  bool shouldRepaint(_TemplatePainter old) => old.template != template;
}

/// An own paper's first page, drawn from its PDF.
class _OwnPicture extends StatelessWidget {
  const _OwnPicture(this.paper);

  final OwnPaper paper;

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    key: ValueKey(PaperThumbnails._key(paper)),
    future: PaperThumbnails.of(paper),
    initialData: PaperThumbnails._ready[PaperThumbnails._key(paper)],
    builder: (context, snap) => switch (snap.data) {
      final png? => Image.memory(
        png,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
      ),
      null when snap.connectionState == ConnectionState.done => const Center(
        child: AppIcon(
          TablerIcons.file_type_pdf,
          size: 24,
          color: EncoreColors.paperInk,
        ),
      ),
      null => const SizedBox.expand(),
    },
  );
}

/// Pictures of own papers' first pages (PNG), each drawn once while the
/// app runs.
abstract final class PaperThumbnails {
  static const _width = 480;

  /// Off in widget tests, where there's no PDF engine to draw with.
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');

  static final _memory = <String, Future<Uint8List?>>{};
  static final _ready = <String, Uint8List>{};
  static final _none = Future<Uint8List?>.value();

  static String _key(OwnPaper p) => '${p.uid} ${p.updatedAt}';

  /// [paper]'s picture; null when its PDF is missing or can't be drawn.
  static Future<Uint8List?> of(OwnPaper paper) {
    if (!enabled) return _none;
    final key = _key(paper);
    return _memory[key] ??= _draw(paper).then((png) {
      if (png == null) {
        // Tried again the next time the window opens: the PDF may still be
        // on its way.
        Timer(const Duration(seconds: 5), () => _memory.remove(key));
      } else {
        _ready[key] = png;
      }
      return png;
    });
  }

  static Future<Uint8List?> _draw(OwnPaper paper) async {
    try {
      final bytes = await OwnPapers.shared.read(paper);
      return await Pdfrx.runAsBackgroundWork(() async {
        final doc = await PdfDocument.openData(bytes);
        try {
          if (doc.pages.isEmpty) return null;
          final page = doc.pages.first;
          final height = (_width * page.height / page.width).round();
          final image = await page.renderForDisplay(
            width: _width,
            height: height,
            fullWidth: _width.toDouble(),
            fullHeight: height.toDouble(),
            backgroundColor: 0xFFFFFFFF,
          );
          if (image == null) return null;
          try {
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            return data?.buffer.asUint8List();
          } finally {
            image.dispose();
          }
        } finally {
          await doc.dispose();
        }
      });
    } on Object catch (e) {
      debugPrint('Picture of paper ${paper.uid} failed: $e');
      return null;
    }
  }
}
