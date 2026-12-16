import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/ensemble/net/ensemble_finder.dart';
import 'package:encore_sheets/features/ensemble/net/ensemble_timing.dart';
import 'package:flutter_test/flutter_test.dart';

/// Waits (in real time) until [done] holds.
Future<void> until(bool Function() done, [String? what]) async {
  final end = DateTime.now().add(const Duration(seconds: 10));
  while (!done()) {
    if (DateTime.now().isAfter(end)) fail('Timed out: ${what ?? ''}');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// Waits in the hundreds of milliseconds instead of seconds.
const quick = EnsembleTiming(
  ping: Duration(milliseconds: 60),
  lost: Duration(milliseconds: 400),
  tellLost: Duration(milliseconds: 500),
  connect: Duration(milliseconds: 400),
  welcome: Duration(milliseconds: 800),
  search: Duration(milliseconds: 300),
  retry: Duration(milliseconds: 40),
  retryMax: Duration(milliseconds: 100),
  goodbye: Duration(milliseconds: 300),
);

/// Looks nowhere: only known addresses work.
const nowhere = EnsembleFinder(broadcast: false, bonjour: false);

/// Wi-Fi between a leader and its followers that can fail: it passes
/// bytes on from [port] to the leader's. [frozen], nothing gets through
/// and nobody is told (a tablet out of range); [cut], connections break.
class FlakyWifi {
  FlakyWifi._(this._server, this.to);

  static Future<FlakyWifi> between(int port) async {
    final w = FlakyWifi._(
      await ServerSocket.bind(InternetAddress.loopbackIPv4, 0),
      port,
    );
    w._server.listen(w._carry);
    return w;
  }

  final ServerSocket _server;
  final int to;
  int get port => _server.port;
  bool frozen = false;

  /// Bytes let through from the leader on each connection, then it breaks
  /// (null: all).
  int? breakAfter;
  int carried = 0;

  /// How fast it is from the leader on each connection (null: no limit).
  int? bytesPerSecond;
  final _sockets = <Socket>[];

  Future<void> _carry(Socket near) async {
    if (frozen) return near.destroy();
    final far = await Socket.connect(InternetAddress.loopbackIPv4, to);
    _sockets.addAll([near, far]);
    for (final s in [near, far]) {
      unawaited(s.done.then<void>((_) {}, onError: (Object _) {}));
    }
    var through = 0;
    void pipe(Socket from, Socket into, {required bool down}) {
      // Ends with its socket.
      // ignore: cancel_subscriptions
      late final StreamSubscription<Uint8List> sub;
      sub = from.listen(
        (b) {
          if (frozen) return;
          if (down) {
            through += b.length;
            carried += b.length;
            if (breakAfter case final n? when through > n) {
              near.destroy();
              far.destroy();
              return;
            }
            if (bytesPerSecond case final speed?) {
              sub.pause(
                Future<void>.delayed(
                  Duration(microseconds: b.length * 1000000 ~/ speed),
                ),
              );
            }
          }
          into.add(b);
        },
        onDone: () => frozen ? null : into.destroy(),
        onError: (Object _) => into.destroy(),
      );
    }

    pipe(near, far, down: false);
    pipe(far, near, down: true);
  }

  void cut() {
    for (final s in _sockets) {
      s.destroy();
    }
    _sockets.clear();
  }

  Future<void> close() async {
    cut();
    await _server.close();
  }
}

Future<void> joinVia(Ensemble follower, Ensemble leader, int port) async {
  final went = await follower.join(
    leader.code!,
    addresses: ['127.0.0.1'],
    port: port,
  );
  expect(went, EnsembleJoin.joined);
}
