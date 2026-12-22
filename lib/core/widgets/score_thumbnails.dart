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

  static final _memory = <(int, DocumentVersion, int), Future<Uint8List?>>{};
  static final _ready = <(int, DocumentVersion, int), Uint8List>{};
  static Future<void> _queue = Future.value();

  // Synchronous lookups during layout use only in-memory revisions.
  static (int, DocumentVersion, int) _key(Score s) =>
      (s.id, documentVersion(s), Library.fileVersion(s));

  static Future<String> _readKey(Score s) async {
    await Library.warmFiles([s]);
    final path = Library.pathOf(s);
    // A piece's first page is any page of its book's PDF.
    final id = s.isItem ? '${s.id}-${s.from}' : '${s.id}';
    if (path == null) return '$id-asset';
    try {
      // A cold cover must not block the reader while the disk responds.
      // ignore: avoid_slow_async_io
      final stat = await File(path).stat();
      return '$id-${stat.modified.millisecondsSinceEpoch}';
    } on FileSystemException {
      return '$id-${documentVersion(s).revision}';
    }
  }

  /// [score]'s thumbnail as PNG bytes, or null when it can't be drawn.
  static Future<Uint8List?> of(Score score) {
    if (!enabled) return Future.value();
    final key = _key(score);
    final hit = _memory.remove(key);
    if (hit != null) return _memory[key] = hit;
    if (_memory.length >= 256) {
      final oldest = _memory.keys.first;
      _memory.remove(oldest);
      _ready.remove(oldest);
    }
    return _memory[key] = _load(score).then((png) {
      if (_memory.containsKey(key)) {
        if (png == null) {
          _memory.remove(key);
        } else {
          _ready[key] = png;
        }
      }
      return png;
    });
  }

  /// Already drawn, for a cover to show at once (no flash on rebuild).
  static Uint8List? ready(Score score) => enabled ? _ready[_key(score)] : null;

  static Future<Uint8List?> _load(Score score) async {
    final key = await _readKey(score);
    // (A score shared for a session, below 0, leaves nothing behind.)
    final file = AppStorage.persistent && score.id >= 0
        ? AppStorage.file('thumbs/$key.png')
        : null;
    try {
      if (file != null) {
        final png = await file.readAsBytes();
        // Written before covers were saved whole: draw it again.
        if (isWholePng(png)) return png;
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

  /// Whether [bytes] are a PNG from its first bytes to its last (the end of
  /// its closing chunk): not one cut off by a full disk.
  @visibleForTesting
  static bool isWholePng(Uint8List bytes) {
    const head = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    const end = [0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82];
    final n = bytes.length;
    return n > head.length + end.length &&
        listEquals(Uint8List.sublistView(bytes, 0, head.length), head) &&
        listEquals(Uint8List.sublistView(bytes, n - end.length), end);
  }

  /// Writes [png] whole or not at all, then removes the score's older
  /// thumbnails.
  static Future<void> _save(File file, int id, Uint8List png) async {
    final part = File('${file.path}.tmp');
    try {
      await file.parent.create(recursive: true);
      try {
        await part.writeAsBytes(png, flush: true);
        await part.rename(file.path);
      } on FileSystemException {
        if (part.existsSync()) await part.delete();
        rethrow;
      }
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
