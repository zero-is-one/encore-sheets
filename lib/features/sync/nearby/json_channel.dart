import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../sync_error.dart';

/// JSON messages, one per line, over a socket: [send] one, or wait for
/// the [next] (in order).
class JsonChannel {
  JsonChannel(this._socket) {
    _sub = _socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            try {
              _deliver((jsonDecode(line) as Map).cast());
            } on Object catch (e) {
              _fail(FormatException('Bad message: $e'));
            }
          },
          onError: (Object e) => _fail(e),
          onDone: () => _fail(const SyncError(SyncProblem.peerLeft)),
        );
  }

  final Socket _socket;
  late final StreamSubscription<String> _sub;
  final _queue = <Map<String, Object?>>[];
  final _waiting = <Completer<Map<String, Object?>>>[];
  Object? _error;

  void _deliver(Map<String, Object?> m) {
    if (_waiting.isNotEmpty) {
      _waiting.removeAt(0).complete(m);
    } else {
      _queue.add(m);
    }
  }

  void _fail(Object e) {
    _error ??= e;
    for (final w in _waiting) {
      w.completeError(e);
    }
    _waiting.clear();
  }

  /// The next message; throws if none comes within [timeout] or the
  /// connection ends.
  Future<Map<String, Object?>> next({
    Duration timeout = const Duration(minutes: 2),
  }) {
    if (_queue.isNotEmpty) return Future.value(_queue.removeAt(0));
    if (_error case final e?) return Future.error(e);
    final c = Completer<Map<String, Object?>>();
    _waiting.add(c);
    return c.future.timeout(timeout);
  }

  void send(Map<String, Object?> m) => _socket.write('${jsonEncode(m)}\n');

  Future<void> close() async {
    await _socket.flush().catchError((Object _) {});
    await _sub.cancel();
    _socket.destroy();
  }
}
