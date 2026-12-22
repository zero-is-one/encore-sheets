import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/widgets/score_document.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../share/share_export.dart';
import 'tool_kit.dart';

/// Pictures of a score's pages, so an assistant that can see images can
/// read what the PDF's text can't tell it: the title on a scanned cover,
/// the key and time signature, a tempo marking, a book's contents page.
abstract final class PageTools {
  static const defaultWidth = 1200;
  static const minWidth = 300;
  static const maxWidth = 2000;

  static final all = [
    McpTool(
      name: 'get_page_image',
      title: 'Get page image',
      description:
          'A picture (PNG) of one page of a score as printed, or with '
          'markings true, with what the user marked on it. Use it to read details the PDF text doesn\'t '
          'give (scanned music has none): title, composer, key and time '
          'signatures, tempo, or a book\'s contents page to make '
          'bookmarks from. Pages are 1-based. Ask for few pages: each is '
          'a large image.',
      properties: {
        'score_id': Schema.scoreId,
        'page': Schema.integer('1-based page, default 1', min: 1),
        'width': Schema.integer(
          'Width in pixels, default $defaultWidth',
          min: minWidth,
          max: maxWidth,
        ),
        'markings': Schema.flag,
      },
      required: ['score_id'],
      readOnly: true,
      run: (args, _) => image(
        args.score('score_id', trashed: true),
        page: args.integer('page', min: 1) ?? 1,
        width:
            args.integer('width', min: minWidth, max: maxWidth) ?? defaultWidth,
        markings: args.flag('markings'),
      ),
    ),
  ];

  /// Page [page] (1-based) of [s] drawn [width] pixels wide: the result
  /// carries the PNG under [toolImage]. With [markings], as the reader
  /// shows it: ink on shown layers, and music cut out or pasted in.
  static Future<Map<String, Object?>> image(
    Score s, {
    required int page,
    int width = defaultWidth,
    bool markings = false,
  }) async {
    if (Library.isMissing(s)) {
      throw ToolError('The PDF of "${s.title}" is missing from the library');
    }
    final drawn = await _draw(s, page, width, markings: markings);
    if (drawn == null) {
      throw ToolError('Page $page of "${s.title}" couldn\'t be drawn');
    }
    final (:png, :count, width: drawnWidth, :height) = drawn;
    return {
      'score_id': s.id,
      'title': s.title,
      'page': page,
      'pages': count,
      'width': drawnWidth,
      'height': height,
      toolImage: png,
    };
  }

  static Future<({Uint8List png, int count, int width, int height})?> _draw(
    Score s,
    int number,
    int width, {
    required bool markings,
  }) async {
    try {
      return await Pdfrx.runAsBackgroundWork(() async {
        final doc = await openScoreDocument(s);
        try {
          final count = doc.pages.length;
          if (number > count) {
            throw ToolError('"${s.title}" has $count pages');
          }
          final page = doc.pages[number - 1];
          final height = (width * page.height / page.width).round();
          if (markings) {
            final dpi = width / page.width * 72;
            final png = await pageWithInk(
              page,
              ScoreInk.of(s.id),
              number - 1,
              dpi: dpi,
            );
            final size = inkPageSize(page, dpi);
            return (
              png: png,
              count: count,
              width: size.width,
              height: size.height,
            );
          }
          final image = await page.renderForDisplay(
            width: width,
            height: height,
            fullWidth: width.toDouble(),
            fullHeight: height.toDouble(),
            backgroundColor: 0xFFFFFFFF,
          );
          if (image == null) return null;
          try {
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            if (data == null) return null;
            return (
              png: data.buffer.asUint8List(),
              count: count,
              width: width,
              height: height,
            );
          } finally {
            image.dispose();
          }
        } finally {
          await doc.dispose();
        }
      });
    } on ToolError {
      rethrow;
    } on Object catch (e) {
      debugPrint('Page image of score ${s.id} failed: $e');
      return null;
    }
  }
}
