import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../../core/storage/app_storage.dart';
import 'carried_images.dart';

const imagePrefix = 'img:';

/// The document the user's stamps and their pictures are saved in.
const stampsDoc = 'stamps';

/// A picture the user made a stamp from: a PNG, its width for its height,
/// and whether it is ink only (an alpha mask drawn in the stamp's
/// colour) or keeps its own colours.
class StampImage {
  StampImage(this.png, this.aspect, {required this.tint});

  final Uint8List png;
  final double aspect;
  final bool tint;
  ui.Image? _decoded;
  Future<void>? _decoding;

  /// What it's called in ink sent to another device.
  late final String carriedId = carriedImageId(toJson());

  Map<String, Object?> toJson() => {
    'png': base64Encode(png),
    'aspect': aspect,
    'tint': tint,
  };

  /// A picture as saved ([toJson]); null when it can't be read.
  static StampImage? fromJson(Object? json) {
    if (json case {'png': final String png, 'aspect': final num aspect}) {
      try {
        return StampImage(
          base64Decode(png),
          aspect.toDouble(),
          tint: json['tint'] != false,
        );
      } on FormatException {
        return null;
      }
    }
    return null;
  }
}

/// The pictures image stamps draw, by key (a placed image stamp stores
/// `img:<key>`). Saved with the user's stamps (`stamps.json`); a picture
/// stays when its stamp is deleted, so stamps already placed keep it.
/// Notifies when a picture has been decoded, so ink repaints with it.
class StampImages extends ChangeNotifier {
  StampImages._() {
    // Read here, not by CustomStamps: a page's ink (or a sync reading the
    // library in the background) can need a picture before any stamp of
    // the user's is asked for.
    if (AppStorage.read(stampsDoc)?['images']
        case final Map<Object?, Object?> j) {
      fromJson(j.cast());
    }
  }
  static final shared = StampImages._();

  final Map<String, StampImage> _all = {};
  int _next = 1;

  StampImage? operator [](String key) => _all[key];

  /// The picture placed stamp [id] (`img:<key>`) draws, or null.
  StampImage? forId(String id) => id.startsWith(imagePrefix)
      ? _all[id.substring(imagePrefix.length)]
      : null;

  /// The id here of the picture another device calls [carried]
  /// ([StampImage.carriedId]), or null.
  String? idOf(String carried) {
    for (final e in _all.entries) {
      if (e.value.carriedId == carried) return '$imagePrefix${e.key}';
    }
    return null;
  }

  /// Adds a picture and returns the id a placed stamp stores for it.
  String add(Uint8List png, double aspect, {required bool tint}) {
    final key = '${_next++}';
    _all[key] = StampImage(png, aspect, tint: tint);
    return '$imagePrefix$key';
  }

  /// [image] decoded, or null while it decodes (listeners hear when it's
  /// ready).
  ui.Image? decoded(StampImage image) {
    if (image._decoded == null) unawaited(_decode(image));
    return image._decoded;
  }

  /// Done once the pictures of placed stamps [ids] can be drawn, for
  /// drawing a page just once (an export).
  Future<void> ready(Iterable<String> ids) =>
      Future.wait([for (final id in ids) ?_pending(id)]);

  Future<void>? _pending(String id) {
    final image = forId(id);
    return image == null || image._decoded != null ? null : _decode(image);
  }

  Future<void> _decode(StampImage image) => image._decoding ??= () async {
    try {
      final codec = await ui.instantiateImageCodec(image.png);
      image._decoded = (await codec.getNextFrame()).image;
      codec.dispose();
      notifyListeners();
    } on Object catch (e) {
      debugPrint('A stamp\'s picture can\'t be read: $e');
    }
  }();

  Map<String, Object?> toJson() => {
    'next': _next,
    'all': {
      for (final MapEntry(:key, :value) in _all.entries) key: value.toJson(),
    },
  };

  void fromJson(Map<String, Object?> j) {
    _all.clear();
    final all = ((j['all'] as Map?) ?? const {}).cast<String, Object?>();
    for (final MapEntry(:key, :value) in all.entries) {
      if (StampImage.fromJson(value) case final image?) _all[key] = image;
    }
    _next = j['next'] as int? ?? _all.length + 1;
    notifyListeners();
  }
}
