import 'package:flutter/foundation.dart';

/// Work begun on this screen that goes on while the app is out of sight:
/// another app's screen it put up (a file picker, the camera, a browser to
/// sign in, the share sheet), or a job that must finish (an import, a
/// sync). Going to the background then isn't leaving the app.
abstract final class AppWork {
  static final _count = ValueNotifier<int>(0);

  /// Fires as work starts and ends.
  static Listenable get changes => _count;

  static bool get busy => _count.value > 0;

  /// Runs [work], which counts until it ends.
  static Future<T> during<T>(Future<T> Function() work) async {
    _count.value++;
    try {
      return await work();
    } finally {
      _count.value--;
    }
  }
}
