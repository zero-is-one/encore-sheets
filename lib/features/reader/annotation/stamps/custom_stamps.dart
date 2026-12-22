import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../../core/pdf/page_shape.dart';
import '../../../../core/storage/app_storage.dart';
import '../ink/ink_json.dart';
import '../ink/ink_model.dart';
import '../ink/ink_page_space.dart';
import 'stamp_catalog.dart';
import 'stamp_images.dart';

/// A stamp saved from the user's own ink: [items] in fractions of a
/// Letter-shaped page, centred on (0, 0).
class CustomStamp {
  CustomStamp(this.id, this.name, this.items, {this.keepColours = false});

  final String id;
  String name;
  final List<InkItem> items;

  /// Placed in its own colours, not the stamp colour (drawn in colour).
  final bool keepColours;

  MyStamp get def => MyStamp(id, name);

  /// Bounds of [items], in page fractions around (0, 0).
  Rect get bounds => inkBounds(items);
}

/// Union of [items]' bounds.
Rect inkBounds(List<InkItem> items) {
  if (items.isEmpty) return Rect.zero;
  var r = items.first.bounds;
  for (final i in items.skip(1)) {
    r = r.expandToInclude(i.bounds);
  }
  return r;
}

/// The user's own stamps, shared by every score and saved to
/// `stamps.json` (so backups carry them).
class CustomStamps extends ChangeNotifier {
  CustomStamps._() {
    final j = AppStorage.read(stampsDoc);
    if (j != null) _readStamps(j);
  }

  static final shared = CustomStamps._();

  final List<CustomStamp> items = [];
  int _next = 1;

  /// Reads `stamps.json` again (after a restore).
  void reload() => fromJson(AppStorage.read(stampsDoc) ?? const {});

  CustomStamp? byId(String id) => items.where((s) => s.id == id).firstOrNull;

  /// Saves [ink] (from a page of [aspect], width over height) as a new
  /// stamp called [name], kept on a Letter-shaped page. With
  /// [keepColours] it's placed in its own colours.
  CustomStamp add(
    String name,
    List<InkItem> ink, {
    double aspect = letterAspect,
    bool keepColours = false,
  }) {
    final letter = inkToLetter(ink, aspect);
    final mid = inkBounds(letter).center;
    final s = CustomStamp('$minePrefix${_next++}', name, [
      for (final i in letter) i.moved(-mid).onLayer(0),
    ], keepColours: keepColours);
    items.add(s);
    _changed();
    return s;
  }

  /// Saves a picture as a new stamp called [name], [height] design points
  /// high (see [StampImages]).
  CustomStamp addImage(
    String name,
    Uint8List png,
    double aspect, {
    required bool tint,
    double height = 60,
  }) {
    final id = StampImages.shared.add(png, aspect, tint: tint);
    return add(name, [
      InkItem(
        kind: InkKind.stamp,
        layer: 0,
        color: const Color(0xFF000000),
        width: height,
        points: const [Offset.zero],
        text: id,
      ),
    ]);
  }

  void rename(String id, String name) {
    byId(id)?.name = name;
    _changed();
  }

  void remove(String id) {
    items.removeWhere((s) => s.id == id);
    _changed();
  }

  /// Puts back [s], removed by [remove], at [index] (undo).
  void restore(CustomStamp s, int index) {
    if (byId(s.id) != null) return;
    items.insert(index.clamp(0, items.length), s);
    _changed();
  }

  /// Adds a stamp another device made (received by sync) as it is, under
  /// a new id here. Returns it.
  CustomStamp adopt(
    String name,
    List<InkItem> ink, {
    bool keepColours = false,
  }) {
    final s = CustomStamp(
      '$minePrefix${_next++}',
      name,
      ink,
      keepColours: keepColours,
    );
    items.add(s);
    _changed();
    return s;
  }

  /// Adds the pictures of stamps placed on another device ([images], by
  /// their [carriedImageId]) that aren't here yet. Returns the id each has
  /// here.
  Map<String, String> adoptImages(Map<String, Object?> images) {
    final ids = <String, String>{};
    var added = false;
    for (final MapEntry(key: id, value: json) in images.entries) {
      if (StampImages.shared.idOf(id) case final had?) {
        ids[id] = had;
      } else if (StampImage.fromJson(json) case final image?) {
        ids[id] = StampImages.shared.add(
          image.png,
          image.aspect,
          tint: image.tint,
        );
        added = true;
      }
    }
    if (added) _changed();
    return ids;
  }

  void _changed() {
    AppStorage.write(stampsDoc, toJson());
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'next': _next,
    'images': StampImages.shared.toJson(),
    'stamps': [
      for (final s in items)
        {
          'id': s.id,
          'name': s.name,
          if (s.keepColours) 'keep': true,
          'ink': inkToJson({0: s.items}),
        },
    ],
  };

  void fromJson(Map<String, Object?> j) {
    StampImages.shared.fromJson(
      ((j['images'] as Map?) ?? const {}).cast<String, Object?>(),
    );
    _readStamps(j);
    notifyListeners();
  }

  void _readStamps(Map<String, Object?> j) {
    items.clear();
    for (final m
        in ((j['stamps'] as List?) ?? const []).cast<Map<Object?, Object?>>()) {
      final read = <int, List<InkItem>>{};
      inkFromJson(read, ((m['ink'] as Map?) ?? const {}).cast());
      final ink = read[0] ?? const [];
      if (m['id'] case final String id when ink.isNotEmpty) {
        items.add(
          CustomStamp(
            id,
            m['name'] as String? ?? 'Stamp',
            ink,
            keepColours: m['keep'] == true,
          ),
        );
      }
    }
    _next = j['next'] as int? ?? items.length + 1;
  }
}
