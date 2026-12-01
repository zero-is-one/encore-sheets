import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'stamp_kinds.dart';
import 'stamps.dart' show stampById;

/// App-wide stamp choices, saved with the preferences: the size, opacity
/// and colour
/// new stamps get, the ones used lately (newest first) and the ones
/// starred (in the order starred), and whether the palette is folded down
/// to a strip.
class StampPrefs extends ChangeNotifier {
  StampPrefs._();
  static final shared = StampPrefs._();

  static const minSize = 16.0;
  static const maxSize = 80.0;
  static const defaultSize = 36.0;
  static const _recentMax = 16;

  double size = defaultSize;
  final List<String> recent = [];
  final List<String> favourites = [];

  /// How opaque new stamps are, [minOpacity] to 1.
  double opacity = 1;
  static const minOpacity = 0.1;

  /// How much the size buttons change [size].
  static const sizeStep = 2.0;

  /// The colour new stamps get; null follows the pen.
  Color? color;

  /// The palette shows only a strip of favourite and recent stamps.
  bool compact = false;

  /// Font size of a newly placed stamp [id] (see `stampFontSize`).
  double sizeFor(String id) => stampFontSize(id, size);

  /// Favourites, then recent stamps, without repeats: the strip's stamps.
  List<String> get quick {
    final seen = <String>{};
    return [
      for (final id in [...favourites, ...recent])
        if (seen.add(id)) id,
    ];
  }

  void setSize(double s) {
    size = s.clamp(minSize, maxSize);
    notifyListeners();
  }

  void setOpacity(double o) {
    opacity = o.clamp(minOpacity, 1);
    notifyListeners();
  }

  void setColor(Color? c) {
    color = c;
    notifyListeners();
  }

  void setCompact(bool c) {
    compact = c;
    notifyListeners();
  }

  bool isFavourite(String id) => favourites.contains(id);

  /// Stars [id], or unstars it if it's starred.
  void toggleFavourite(String id) {
    if (!favourites.remove(id)) favourites.add(id);
    notifyListeners();
  }

  /// Forgets [id] everywhere (one of the user's stamps was deleted).
  void forget(String id) {
    recent.remove(id);
    favourites.remove(id);
    notifyListeners();
  }

  void used(String id) {
    recent
      ..remove(id)
      ..insert(0, id);
    if (recent.length > _recentMax) recent.removeLast();
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'size': size,
    'opacity': opacity,
    'recent': [...recent],
    'favourites': [...favourites],
    if (color case final c?) 'color': c.toARGB32(),
    'compact': compact,
  };

  void fromJson(Map<String, Object?> j) {
    size = ((j['size'] as num?)?.toDouble() ?? defaultSize).clamp(
      minSize,
      maxSize,
    );
    opacity = ((j['opacity'] as num?)?.toDouble() ?? 1).clamp(minOpacity, 1);
    List<String> ids(Object? l) => [
      for (final id in (l as List?) ?? const [])
        if (id is String && stampById(id) != null) id,
    ];
    recent
      ..clear()
      ..addAll(ids(j['recent']));
    favourites
      ..clear()
      ..addAll(ids(j['favourites']));
    color = switch (j['color']) {
      final int c => Color(c),
      _ => null,
    };
    compact = j['compact'] == true;
    notifyListeners();
  }
}

/// The colours stamps can be given: the bar's three, then green, purple
/// and orange.
const stampColors = <Color>[
  Color(0xFF111111),
  Color(0xFFDC2626),
  Color(0xFF2563EB),
  Color(0xFF16A34A),
  Color(0xFF7C3AED),
  Color(0xFFEA580C),
];
