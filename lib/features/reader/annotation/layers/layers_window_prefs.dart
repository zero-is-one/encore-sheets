import 'package:flutter/widgets.dart';

/// The Layers window over the page while marking up: whether it's on,
/// folded to the layer's name, and where it sits. Saved with the
/// preferences (`PrefsStore`).
class LayersWindowPrefs extends ChangeNotifier {
  LayersWindowPrefs._();
  static final shared = LayersWindowPrefs._();

  /// It's on: it shows whenever a score is being marked up.
  bool get open => _open;
  bool _open = false;

  /// Folded to the name of the layer drawn on.
  bool get folded => _folded;
  bool _folded = false;

  /// Where it was dragged to, as parts (0–1) of the room beside it; null
  /// in the corner it starts in.
  Offset? get place => _place;
  Offset? _place;

  void show({required bool on}) {
    _open = on;
    notifyListeners();
  }

  void fold({required bool on}) {
    _folded = on;
    notifyListeners();
  }

  void moveTo(Offset place) {
    _place = Offset(place.dx.clamp(0, 1), place.dy.clamp(0, 1));
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'open': _open,
    'folded': _folded,
    'x': ?_place?.dx,
    'y': ?_place?.dy,
  };

  void fromJson(Map<String, Object?> j) {
    _open = j['open'] as bool? ?? false;
    _folded = j['folded'] as bool? ?? false;
    _place = switch ((j['x'], j['y'])) {
      (final num x, final num y) => Offset(
        x.toDouble().clamp(0, 1),
        y.toDouble().clamp(0, 1),
      ),
      _ => null,
    };
    notifyListeners();
  }
}
