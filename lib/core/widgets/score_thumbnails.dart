import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../library/library.dart';
import '../models/score.dart';
import '../storage/app_storage.dart';
import 'score_document.dart';

/// Small pictures of each score's first page, for its cover in lists. Each
/// is drawn from the PDF once, kept in memory, and saved under `thumbs/` in
/// the library folder, so the next run doesn't draw it again. A page edit
/// rewrites the PDF, and with it comes a new thumbnail.
///
/// Drawing happens one score at a time, behind whatever the reader is
/// drawing, so opening a list never holds up the page.
abstract final class ScoreThumbnails {
  /// Width of a thumbnail in pixels: sharp at the largest cover (96 px in
  /// Score details) on a 2.5x screen.
  static const width = 240;

  /// Off in widget tests, where there's no PDF engine to draw with.
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');

  static final _memory = <String, Future<Uint8List?>>{};
  static Future<void> _queue = Future.value();

  /// The score and its PDF's version: when the file last changed (page
  /// edits rewrite it), which also holds from one run to the next.
  ///
  /// Kept per score until its PDF may have changed (a page edit, or the
  /// library's files looked at again, see [Library.filesGeneration]):
  /// every cover asks on every build, and the disk is slow to answer.
  static String _key(Score s) {
    final revision = Library.revisionOf(s.id);
    final generation = Library.filesGeneration;
    final kept = _keys[s];
    if (kept != null &&
        kept.revision == revision &&
        kept.generation == generation) {
      return kept.key;
    }
    final key = _readKey(s);
    _keys[s] = (revision: revision, generation: generation, key: key);
    return key;
  }

  static final _keys = Expando<({int revision, int generation, String key})>();

  static String _readKey(Score s) {
    final path = Library.pathOf(s);
    if (path == null) return '${s.id}-asset';
    try {
      return '${s.id}-${File(path).lastModifiedSync().millisecondsSinceEpoch}';
    } on FileSystemException {
      return '${s.id}-${Library.revisionOf(s.id)}';
    }
  }

  /// [score]'s thumbnail as PNG bytes, or null when it can't be drawn.
  static Future<Uint8List?> of(Score score) {
    if (!enabled) return Future.value();
    return _memory.putIfAbsent(_key(score), () => _load(score));
  }

  /// Already drawn, for a cover to show at once (no flash on rebuild).
  static Uint8List? ready(Score score) => enabled ? _ready[_key(score)] : null;
  static final _ready = <String, Uint8List>{};

  static Future<Uint8List?> _load(Score score) async {
    final key = _key(score);
    final file = AppStorage.persistent
        ? AppStorage.file('thumbs/$key.png')
        : null;
    try {
      if (file != null && file.existsSync()) {
        return _ready[key] = await file.readAsBytes();
      }
    } on FileSystemException {
      // Unreadable: draw it again.
    }
    // One at a time: each waits for the one before it.
    final done = Completer<Uint8List?>();
    _queue = _queue.then((_) async {
      done.complete(await _draw(score));
    });
    final png = await done.future;
    if (png == null) return null;
    _ready[key] = png;
    if (file != null) unawaited(_save(file, score.id, png));
    return png;
  }

  static Future<Uint8List?> _draw(Score score) async {
    try {
      return await Pdfrx.runAsBackgroundWork(() async {
        final doc = await openScoreDocument(score);
        try {
          if (doc.pages.isEmpty) return null;
          final page = doc.pages.first;
          final height = (width * page.height / page.width).round();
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
            return data?.buffer.asUint8List();
          } finally {
            image.dispose();
          }
        } finally {
          await doc.dispose();
        }
      });
    } on Object catch (e) {
      debugPrint('Thumbnail for score ${score.id} failed: $e');
      return null;
    }
  }

  /// Writes [png], then removes the score's older thumbnails.
  static Future<void> _save(File file, int id, Uint8List png) async {
    try {
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png);
      await for (final f in file.parent.list()) {
        final name = f.uri.pathSegments.last;
        if (f is File && name.startsWith('$id-') && f.path != file.path) {
          await f.delete();
        }
      }
    } on FileSystemException catch (e) {
      debugPrint('Saving thumbnail ${file.path} failed: $e');
    }
  }
}
