import 'package:material_ui/material_ui.dart';

/// How link markers look everywhere in the app: the default radius (on
/// screen, whatever the zoom), whether the circle has an outline and shows
/// its number, and how strongly it's filled. Saved with the preferences.
class LinkLook extends ChangeNotifier {
  static final shared = LinkLook();

  static const minSize = 12.0;
  static const maxSize = 48.0;
  static const defaultSize = 24.0;

  double size = defaultSize;
  bool outline = true;
  bool numbers = true;

  /// The start circle's fill (0–1); the landing circle is fainter.
  double opacity = 0.45;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
    'size': size,
    'outline': outline,
    'numbers': numbers,
    'opacity': opacity,
  };

  void fromJson(Map<String, Object?> j) {
    size = ((j['size'] as num?)?.toDouble() ?? defaultSize).clamp(
      minSize,
      maxSize,
    );
    outline = j['outline'] as bool? ?? true;
    numbers = j['numbers'] as bool? ?? true;
    opacity = ((j['opacity'] as num?)?.toDouble() ?? 0.45).clamp(0.1, 1.0);
  }
}
