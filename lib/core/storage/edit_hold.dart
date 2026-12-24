import 'dart:async';

import 'package:flutter/foundation.dart';

/// Holds off the user's edits for the moment a sync writes its changes, so
/// neither goes over the other. `EditHoldFrame` keeps touches out
/// meanwhile, and an assistant's changes wait ([over]).
///
/// Comparing, transferring files and keeping a snapshot don't need it: what
/// was edited during those is noticed, and the sync plans again.
abstract final class EditHold {
  static final _held = ValueNotifier(0);

  /// Fires as edits are held off and let through again.
  static Listenable get changes => _held;

  static bool get on => _held.value > 0;

  static Completer<void>? _over;

  /// Waits until edits are let through (at once when they are).
  static Future<void> get over async {
    while (on) {
      await (_over ??= Completer<void>()).future;
    }
  }

  /// Ends what the user is in the middle of (a stroke, a drag): set by the
  /// frame that shows the app.
  static Future<void> Function()? settle;

  /// Runs [work] with edits held off.
  static Future<T> run<T>(Future<T> Function() work) async {
    _held.value++;
    try {
      await settle?.call();
      return await work();
    } finally {
      _held.value--;
      if (!on) {
        final over = _over;
        _over = null;
        over?.complete();
      }
    }
  }
}
