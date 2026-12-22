import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Keeps the screen on while anything in the app wants it: the reader, a
/// sync. The system knows only on and off, so one of them being done must
/// not turn it off for the other.
abstract final class KeepAwake {
  static final _owners = <Object>{};

  /// Turns the screen's staying on on or off; replaced in tests.
  @visibleForTesting
  static Future<void> Function(bool on) toggle = _toggle;
  static Future<void> _toggle(bool on) => WakelockPlus.toggle(enable: on);

  @visibleForTesting
  static void resetToggle() {
    _owners.clear();
    toggle = _toggle;
  }

  /// Whether [owner] wants the screen on from now on.
  static void set(Object owner, {required bool on}) {
    if (on) {
      _owners.add(owner);
    } else {
      _owners.remove(owner);
    }
    unawaited(toggle(_owners.isNotEmpty).catchError((Object _) {}));
  }
}
