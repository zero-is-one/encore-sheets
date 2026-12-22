import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/painting.dart';

import '../stamps/stamps.dart' show StampImages;
import 'ink_model.dart';
import 'ink_text_metrics.dart';
import 'ink_tone.dart';

/// A page's settled ink, recorded once as a picture and replayed on every
/// paint until what it shows changes: its items, selection, size, paper
/// tone or variable width, a face loading (when it has text or stamps) or a stamp's
/// picture decoding (when it has picture stamps). Owned by one layer;
/// [dispose] it with that.
class InkPictureCache {
  ui.Picture? _picture;
  List<InkItem> _items = const [];
  Set<int> _selected = const {};
  Size _size = Size.zero;
  double _amount = 0;
  InkTone? _tone;
  bool _outlined = false;
  int _fonts = 0;
  int _images = 0;

  /// The picture of [items] (and the rest) on a page of [size], recorded
  /// by [record] when the last one is out of date.
  ui.Picture pictureOf({
    required List<InkItem> items,
    required Set<int> selected,
    required Size size,
    required double amount,
    required InkTone? tone,
    required bool outlined,
    required void Function(Canvas canvas) record,
  }) {
    final text = items.any(
      (i) => i.kind == InkKind.text || i.kind == InkKind.stamp,
    );
    final pictures = items.any(
      (i) =>
          i.kind == InkKind.stamp && StampImages.shared.forId(i.text) != null,
    );
    final fonts = text ? inkFontsVersion : 0;
    final images = pictures ? stampImagesVersion : 0;
    final kept = _picture;
    if (kept != null &&
        _size == size &&
        _amount == amount &&
        _tone == tone &&
        _outlined == outlined &&
        _fonts == fonts &&
        _images == images &&
        listEquals(_items, items) &&
        setEquals(_selected, selected)) {
      return kept;
    }
    final recorder = ui.PictureRecorder();
    record(Canvas(recorder, Offset.zero & size));
    kept?.dispose();
    _items = items;
    _selected = selected;
    _size = size;
    _amount = amount;
    _tone = tone;
    _outlined = outlined;
    _fonts = fonts;
    _images = images;
    return _picture = recorder.endRecording();
  }

  void dispose() {
    _picture?.dispose();
    _picture = null;
  }
}

/// Goes up each time a stamp's picture decodes.
int get stampImagesVersion {
  if (!_watchingImages) {
    _watchingImages = true;
    StampImages.shared.addListener(() => _imagesVersion++);
  }
  return _imagesVersion;
}

var _watchingImages = false;
var _imagesVersion = 0;
