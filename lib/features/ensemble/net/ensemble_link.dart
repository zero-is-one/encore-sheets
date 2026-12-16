import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// A line-per-message JSON link over [socket]: [send] writes one, and
/// every message heard goes to [onMessage]. [onClosed] runs once, when
/// the other side goes or the link fails (not after [close]).
class EnsembleLink {
  EnsembleLink(this.socket, {required this.onMessage, required this.onClosed}) {
    // Page turns go out at once, not gathered into bigger packets.
    try {
      socket.setOption(SocketOption.tcpNoDelay, true);
    } on Object {
      // Only slower without it.
    }
    unawaited(socket.done.then<void>((_) {}, onError: (Object _) => _closed()));
    _sub = socket
        .map<List<int>>((bytes) {
          // Any bytes count: a long message still coming in means the
          // other side is there.
          heard = DateTime.now();
          return bytes;
        })
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          _line,
          onDone: _closed,
          onError: (Object _) => _closed(),
          cancelOnError: true,
        );
  }

  final Socket socket;
  void Function(Map<Object?, Object?>) onMessage;
  VoidCallback onClosed;
  late final StreamSubscription<String> _sub;
  bool _done = false;

  /// When anything last came in.
  DateTime heard = DateTime.now();

  bool get isOpen => !_done;

  void _line(String line) {
    if (_done) return;
    final Object? m;
    try {
      m = jsonDecode(line);
    } on FormatException {
      return;
    }
    if (m is Map) onMessage(m);
  }

  void _closed() {
    if (_done) return;
    _done = true;
    socket.destroy();
    onClosed();
  }

  /// Sends [m]; false if the link has gone.
  bool send(Map<String, Object?> m) {
    if (_done) return false;
    try {
      socket.write('${jsonEncode(m)}\n');
      return true;
    } on Object {
      return false;
    }
  }

  void close() {
    _done = true;
    unawaited(_sub.cancel());
    socket.destroy();
  }

  /// Sends [m] as the last message and closes once it has gone out, or
  /// after [within] (the other side may not be there to take it).
  Future<void> finish(
    Map<String, Object?> m, {
    required Duration within,
  }) async {
    if (_done) return close();
    send(m);
    _done = true;
    try {
      await (() async {
        await socket.flush();
        // Closed for writing only: the rest of what's coming in is read
        // and dropped until the other side closes too, so the last
        // message isn't lost to a reset.
        await socket.close();
        await _sub.asFuture<void>();
      })().timeout(within);
    } on Object {
      // Gone already, or not answering.
    }
    close();
  }
}
