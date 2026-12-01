import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

const imagePrefix = 'img:';

/// A picture the user made a stamp from: a PNG, its width for its height,
/// and whether it is ink only (an alpha mask drawn in the stamp's
/// colour) or keeps its own colours.
class StampImage {
  StampImage(this.png, this.aspect, {required this.tint});

  final Uint8List png;
  final double aspect;
  final bool tint;
  ui.Image? _decoded;
  bool _decoding = false;
}

/// The pictures image stamps draw, by key (a placed image stamp stores
/// `img:<key>`). Saved with the user's stamps (`stamps.json`); a picture
/// stays when its stamp is deleted, so stamps already placed keep it.
/// Notifies when a picture has been decoded, so ink repaints with it.
class StampImages extends ChangeNotifier {
  StampImages._();
  static final shared = StampImages._();

  final Map<String, StampImage> _all = {};
  int _next = 1;

  StampImage? operator [](String key) => _all[key];

  /// The picture placed stamp [id] (`img:<key>`) draws, or null.
  StampImage? forId(String id) => id.startsWith(imagePrefix)
      ? _all[id.substring(imagePrefix.length)]
      : null;

  /// Adds a picture and returns the id a placed stamp stores for it.
  String add(Uint8List png, double aspect, {required bool tint}) {
    final key = '${_next++}';
    _all[key] = StampImage(png, aspect, tint: tint);
    return '$imagePrefix$key';
  }

  /// [image] decoded, or null while it decodes (listeners hear when it's
  /// ready).
  ui.Image? decoded(StampImage image) {
    if (image._decoded == null && !image._decoding) {
      image._decoding = true;
      ui.decodeImageFromList(image.png, (img) {
        image._decoded = img;
        notifyListeners();
      });
    }
    return image._decoded;
  }

  Map<String, Object?> toJson() => {
    'next': _next,
    'all': {
      for (final MapEntry(:key, :value) in _all.entries)
        key: {
          'png': base64Encode(value.png),
          'aspect': value.aspect,
          'tint': value.tint,
        },
    },
  };

  void fromJson(Map<String, Object?> j) {
    _all.clear();
    final all = ((j['all'] as Map?) ?? const {}).cast<String, Object?>();
    for (final MapEntry(:key, :value) in all.entries) {
      if (value case {'png': final String png, 'aspect': final num aspect}) {
        try {
          _all[key] = StampImage(
            base64Decode(png),
            aspect.toDouble(),
            tint: (value as Map)['tint'] != false,
          );
        } on FormatException {
          continue;
        }
      }
    }
    _next = j['next'] as int? ?? _all.length + 1;
    notifyListeners();
  }
}
