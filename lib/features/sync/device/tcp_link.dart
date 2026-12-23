import 'dart:io';

import 'connection.dart';

/// A [ByteLink] over a TCP socket (Wi-Fi).
class TcpLink implements ByteLink {
  TcpLink(this.socket) {
    socket.setOption(SocketOption.tcpNoDelay, true);
  }

  final Socket socket;

  @override
  Stream<List<int>> get input => socket;

  /// A socket takes no writes while it flushes: they're [_held] until then.
  Future<void>? _flushing;
  final _held = <List<int>>[];

  @override
  void write(List<int> bytes) =>
      _flushing == null ? socket.add(bytes) : _held.add(bytes);

  @override
  Future<void> flush() => _flushing ??= _flush().whenComplete(() {
    _flushing = null;
    _release();
  });

  Future<void> _flush() async {
    await socket.flush();
    while (_held.isNotEmpty) {
      _release();
      await socket.flush();
    }
  }

  void _release() {
    final held = [..._held];
    _held.clear();
    held.forEach(socket.add);
  }

  /// How long [close] waits for what's still going out.
  static const _lastWait = Duration(seconds: 2);

  @override
  Future<void> close() async {
    try {
      // The other device may be out of reach, and nothing goes out any more.
      await flush().timeout(_lastWait);
    } on Object {
      // Already gone.
    }
    socket.destroy();
  }

  /// Connects to [address]:[port] (10 s at most).
  static Future<TcpLink> connect(String address, int port) async {
    try {
      // Closed with the link.
      // ignore: close_sinks
      final s = await Socket.connect(
        address,
        port,
        timeout: const Duration(seconds: 10),
      );
      return TcpLink(s);
    } on Object {
      throw const DeviceError(DeviceProblem.unreachable);
    }
  }
}
