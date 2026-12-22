import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Finding another device on the local network by a short code: one
/// device [answer]s UDP broadcasts on a port that ask for its code
/// (`<prefix>?<code>`), replying `<prefix>!<code>:<payload>` (such as the
/// TCP port it listens on); the other [find]s it by broadcasting the
/// question.
class LanBeacon {
  LanBeacon._(this._port, this._question, this._reply);

  final int _port;
  final String _question;
  final List<int> _reply;
  RawDatagramSocket? _udp;
  bool _closed = false;

  /// Answers questions for [code] on UDP [port] with [payload] until
  /// [close]d.
  static Future<LanBeacon> answer({
    required int port,
    required String prefix,
    required String code,
    required String payload,
  }) async {
    final beacon = LanBeacon._(
      port,
      '$prefix?$code',
      utf8.encode('$prefix!$code:$payload'),
    );
    await beacon._listen();
    return beacon;
  }

  Future<void> _listen() async {
    final udp = await RawDatagramSocket.bind(
      InternetAddress.anyIPv4,
      _port,
      reuseAddress: true,
    );
    if (_closed) {
      udp.close();
      return;
    }
    _udp = udp;
    udp.listen(
      (e) {
        if (e != RawSocketEvent.read) return;
        final d = udp.receive();
        if (d == null) return;
        if (utf8.decode(d.data, allowMalformed: true) == _question) {
          udp.send(_reply, d.address, d.port);
        }
      },
      // A reply that can't be sent (the network went) closes the socket.
      onError: (Object _) {},
      onDone: _listenAgain,
    );
  }

  Future<void> _listenAgain() async {
    while (!_closed) {
      try {
        return await _listen();
      } on SocketException {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  void close() {
    _closed = true;
    _udp?.close();
  }

  /// Broadcasts the question for [code] on UDP [port] every half second,
  /// [tries] times. Returns who answered and their payload, or null.
  static Future<(InternetAddress, String)?> find({
    required int port,
    required String prefix,
    required String code,
    int tries = 10,
  }) async {
    final udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0)
      ..broadcastEnabled = true;
    final found = Completer<(InternetAddress, String)?>();
    udp.listen(
      (e) {
        if (e != RawSocketEvent.read) return;
        final d = udp.receive();
        if (d == null) return;
        final msg = utf8.decode(d.data, allowMalformed: true);
        if (msg.startsWith('$prefix!$code:') && !found.isCompleted) {
          found.complete((d.address, msg.substring('$prefix!$code:'.length)));
        }
      },
      // No network: the socket is closed, and nobody is found this time.
      onError: (Object _) {},
    );
    for (var i = 0; i < tries && !found.isCompleted; i++) {
      udp.send(
        utf8.encode('$prefix?$code'),
        InternetAddress('255.255.255.255'),
        port,
      );
      await Future.any([
        found.future,
        Future<void>.delayed(const Duration(milliseconds: 500)),
      ]);
    }
    udp.close();
    return found.isCompleted ? found.future : null;
  }
}
