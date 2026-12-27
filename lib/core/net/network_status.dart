import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';

/// Whether the device has a network connection (Wi-Fi, mobile data,
/// Ethernet…), kept current. It can't tell whether that network reaches
/// the internet; a failed request still has to say so. On Windows one
/// without internet counts as none.
class NetworkStatus extends ValueNotifier<bool> {
  NetworkStatus._() : super(false) {
    try {
      final c = Connectivity();
      _sub = c.onConnectivityChanged.listen(_update, onError: (_) {});
      void check() =>
          unawaited(c.checkConnectivity().then(_update, onError: (_) {}));
      check();
      // An iPad doesn't tell of changes made in the background (Wi-Fi turned
      // on in Settings).
      _resumed = AppLifecycleListener(onResume: check);
    } on Object {
      // No plugin (tests): stay online.
    }
  }

  /// The app's status, started on first use.
  static final shared = NetworkStatus._();

  StreamSubscription<List<ConnectivityResult>>? _sub;

  AppLifecycleListener? _resumed;

  /// True while the device has no network at all.
  bool get offline => value;

  void _update(List<ConnectivityResult> r) =>
      value = r.isEmpty || r.every((c) => c == ConnectivityResult.none);

  @override
  void dispose() {
    _resumed?.dispose();
    unawaited(_sub?.cancel());
    super.dispose();
  }
}
