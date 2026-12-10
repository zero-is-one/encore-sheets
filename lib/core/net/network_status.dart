import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Whether the device has a network connection (Wi-Fi, mobile data,
/// Ethernet…), kept current. It can't tell whether that network reaches
/// the internet; a failed request still has to say so.
class NetworkStatus extends ValueNotifier<bool> {
  NetworkStatus._() : super(false) {
    try {
      final c = Connectivity();
      _sub = c.onConnectivityChanged.listen(_update, onError: (_) {});
      unawaited(c.checkConnectivity().then(_update, onError: (_) {}));
    } on Object {
      // No plugin (tests): stay online.
    }
  }

  /// The app's status, started on first use.
  static final shared = NetworkStatus._();

  StreamSubscription<List<ConnectivityResult>>? _sub;

  /// True while the device has no network at all.
  bool get offline => value;

  void _update(List<ConnectivityResult> r) =>
      value = r.isEmpty || r.every((c) => c == ConnectivityResult.none);

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }
}
