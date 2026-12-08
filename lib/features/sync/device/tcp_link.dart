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

  @override
  void write(List<int> bytes) => socket.add(bytes);

  @override
  Future<void> flush() => socket.flush();

  @override
  Future<void> close() async {
    try {
      await socket.flush();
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
