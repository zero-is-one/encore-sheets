import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ticks when a hovering pen moves out of range on Android: Flutter
/// reports its moves there but not its leaving, so the native side
/// ("encore/pen_hover", PenHover.kt) does. Elsewhere Flutter reports both,
/// and this never ticks.
class PenHover extends ChangeNotifier {
  static final shared = PenHover();

  static const channel = MethodChannel('encore/pen_hover');

  void init() {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'left') notifyListeners();
    });
  }
}
