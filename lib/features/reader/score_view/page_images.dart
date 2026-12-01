import 'dart:ui' as ui;

import 'package:pdfrx/pdfrx.dart';

/// The last drawings of a few pages, to show in place of a blank page
/// while a new reader draws its own. A setlist's next piece is drawn
/// beside the last page (ready for a swipe), so when the reader for it
/// takes over, its first page is there at once instead of a white flash.
///
/// Pages are full-screen images, so only [_max] are kept.
abstract final class PageImages {
  static const _max = 4;
  // Map literals keep insertion order: the first key is the oldest.
  static final _kept =
      <(PdfDocument, int), ({ui.Image source, ui.Image copy})>{};

  /// Keeps [image] as the drawing of [document]'s page [pageNumber].
  static void keep(PdfDocument document, int pageNumber, ui.Image image) {
    final key = (document, pageNumber);
    final old = _kept.remove(key);
    if (old != null && identical(old.source, image)) {
      _kept[key] = old;
      return;
    }
    old?.copy.dispose();
    _kept[key] = (source: image, copy: image.clone());
    while (_kept.length > _max) {
      final first = _kept.keys.first;
      _kept.remove(first)!.copy.dispose();
    }
  }

  /// The kept drawing of [document]'s page [pageNumber], if any.
  static ui.Image? of(PdfDocument document, int pageNumber) =>
      _kept[(document, pageNumber)]?.copy;
}
