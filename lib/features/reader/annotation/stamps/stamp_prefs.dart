import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../../../core/theme/ink_colors.dart';
import 'stamp_kinds.dart';
import 'stamps.dart' show stampById;

/// App-wide stamp choices, saved with the preferences: the size, opacity
/// and colour
/// new stamps get, the ones used lately (newest first) and the ones
/// starred (in the order starred), and whether the stamps card shows its
/// settings tray.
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

  /// The color new stamps get.
  Color color = defaultColor;
  static const defaultColor = InkColors.black;

  /// The stamps card shows its tray: size, opacity, colour, New stamp.
  bool trayOpen = false;

  /// Font size of a newly placed stamp [id] (see `stampFontSize`).
  double sizeFor(String id) => stampFontSize(id, size);

  void setSize(double s) {
    size = s.clamp(minSize, maxSize);
    notifyListeners();
  }

  void setOpacity(double o) {
    opacity = o.clamp(minOpacity, 1);
    notifyListeners();
  }

  void setColor(Color c) {
    color = c;
    notifyListeners();
  }

  void setTrayOpen(bool open) {
    trayOpen = open;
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
    'color': color.toARGB32(),
    'tray': trayOpen,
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
    // Saved before stamps lost the follow-the-pen choice: no color.
    color = switch (j['color']) {
      final int c => Color(c),
      _ => defaultColor,
    };
    trayOpen = j['tray'] == true;
    notifyListeners();
  }
}

/// The colours stamps can be given: the bar's three, then green, purple
/// and orange.
const stampColors = <Color>[
  InkColors.black,
  InkColors.red,
  InkColors.blue,
  InkColors.green,
  InkColors.violet,
  InkColors.orange,
];
