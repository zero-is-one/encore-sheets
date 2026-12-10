import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../job/import_units.dart';
import 'cloud_drive.dart';

/// First-page pictures of a cloud drive's files, for the browser's
/// thumbnail grid. A picture needs the whole file, so only files up to
/// [maxBytes] get one; the most recent downloads are kept, so importing
/// one of them doesn't download it again. A few download at a time.
class CloudThumbnails {
  CloudThumbnails(this._drive);

  final Future<CloudDrive> _drive;

  /// Files larger than this (or of unknown size) show their type's icon.
  static const maxBytes = 8 * 1024 * 1024;

  /// The picture's width in pixels.
  static const width = 240;

  /// Off in widget tests: pdfrx needs its native library.
  @visibleForTesting
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');

  static const _parallel = 3;

  /// How much of the downloaded files to keep for importing.
  static const _keepBytes = 48 * 1024 * 1024;

  /// Files downloaded for their pictures, oldest first.
  final _kept = <String, Uint8List>{};
  int _keptBytes = 0;
  final _pictures = <String, Future<Uint8List?>>{};
  final _ready = <String, Uint8List>{};
  final _waiting = <Completer<void>>[];
  int _running = 0;

  /// Whether [file] gets a picture.
  static bool canDraw(CloudEntry file) {
    final size = file.size;
    if (file.folder || size == null || size > maxBytes) return false;
    return _isPdf(file) || _isImage(file);
  }

  static bool _isPdf(CloudEntry f) => ImportKind.of(f.name) == ImportKind.pdf;
  static bool _isImage(CloudEntry f) =>
      ImportKind.of(f.name) == ImportKind.image;

  /// [file]'s picture if it's already drawn.
  Uint8List? ready(CloudEntry file) => _ready[file.id];

  /// [file]'s picture (PNG, or the image itself), or null if it has none
  /// or can't be drawn.
  Future<Uint8List?> of(CloudEntry file) {
    if (!enabled || !canDraw(file)) return Future.value();
    return _pictures[file.id] ??= _draw(file);
  }

  /// [file]'s bytes: the copy kept for its picture, else downloaded.
  Future<Uint8List> download(CloudEntry file) async =>
      _kept[file.id] ?? (await _drive).download(file);

  Future<Uint8List?> _draw(CloudEntry file) async {
    try {
      final bytes = await _limited(
        () async => (await _drive).download(file),
      );
      _keep(file.id, bytes);
      final png = _isPdf(file) ? await _firstPage(bytes) : bytes;
      if (png != null) _ready[file.id] = png;
      return png;
    } on Object catch (e) {
      debugPrint('Cloud thumbnail for ${file.name} failed: $e');
      return null;
    }
  }

  /// Keeps [bytes] for importing, dropping the oldest past [_keepBytes].
  void _keep(String id, Uint8List bytes) {
    _kept[id] = bytes;
    _keptBytes += bytes.length;
    while (_keptBytes > _keepBytes && _kept.length > 1) {
      _keptBytes -= _kept.remove(_kept.keys.first)!.length;
    }
  }

  Future<T> _limited<T>(Future<T> Function() work) async {
    if (_running >= _parallel) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    _running++;
    try {
      return await work();
    } finally {
      _running--;
      if (_waiting.isNotEmpty) _waiting.removeAt(0).complete();
    }
  }

  static Future<Uint8List?> _firstPage(Uint8List pdf) =>
      Pdfrx.runAsBackgroundWork(() async {
        final doc = await PdfDocument.openData(pdf);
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
            final data = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            return data?.buffer.asUint8List();
          } finally {
            image.dispose();
          }
        } finally {
          await doc.dispose();
        }
      });
}
