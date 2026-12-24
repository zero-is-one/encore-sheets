import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'frames.dart';

/// A two-way byte stream to another device (a TCP socket, a Bluetooth
/// channel).
abstract class ByteLink {
  Stream<List<int>> get input;
  void write(List<int> bytes);

  /// Waits until what was written has gone out (or buffered by the
  /// system), so a large file doesn't pile up in memory.
  Future<void> flush();
  Future<void> close();
}

/// Why talking to another device failed.
enum DeviceProblem {
  /// The connection dropped or went quiet.
  lost,

  /// The other device refused (its owner tapped Refuse).
  refused,

  /// The other device is busy with another sync.
  busy,

  /// The other device runs an app version that syncs differently.
  version,

  /// Couldn't reach the other device.
  unreachable,

  /// The other device couldn't do what was asked ([DeviceError.detail]).
  failed,

  /// The other device runs the sync, and it ended there; its screen says
  /// why.
  ended,
}

class DeviceError implements Exception {
  const DeviceError(this.problem, [this.detail = '']);

  final DeviceProblem problem;
  final String detail;

  @override
  String toString() =>
      'DeviceError: ${problem.name}${detail.isEmpty ? '' : ' ($detail)'}';
}

/// Answers a request from the other device (null: an empty reply).
typedef RequestHandler = Future<Map<String, Object?>?> Function(
  Map<String, Object?> request,
);

/// Gives the file with a hash the other device asked for (null: none).
typedef FileHandler = Future<File?> Function(String hash);

/// Messages between two devices over a [ByteLink]: JSON messages (gzipped
/// when large), requests with replies, files streamed in pieces, and
/// keep-alives so a long pause (a question on the other screen) doesn't
/// drop the connection.
class DeviceConnection {
  DeviceConnection(
    this.link, {
    this.idleTimeout = const Duration(seconds: 60),
    Duration keepAliveEvery = const Duration(seconds: 10),
  }) {
    // Bound, not `transform`: a socket is a stream of `Uint8List`, which
    // refuses a transformer of `List<int>`.
    _sub = const FrameReader()
        .bind(
          link.input.map((bytes) {
            // Each piece counts: a whole library is one frame, which may
            // take minutes, with no keep-alive getting past it.
            if (bytes.isNotEmpty) _touch();
            return bytes;
          }),
        )
        .listen(
          _frame,
          onError: (Object e) => _fail(e),
          onDone: () {
            _fail(const DeviceError(DeviceProblem.lost));
          },
        );
    _keepAlive = Timer.periodic(keepAliveEvery, (_) {
      if (_error == null) _write(Frame(FrameType.keepAlive, _empty));
    });
    // Ending is normal: only those waiting on [done] hear why.
    _closed.future.ignore();
    _touch();
  }

  static final _empty = Uint8List(0);

  final ByteLink link;
  final Duration idleTimeout;

  /// Answers requests ([request] on the other side).
  RequestHandler? onRequest;

  /// Gives files ([fetchFile] on the other side).
  FileHandler? onFile;

  late final StreamSubscription<Frame> _sub;
  late final Timer _keepAlive;
  Timer? _idle;
  Object? _error;
  int _nextId = 1;

  final _replies = <int, Completer<Map<String, Object?>>>{};
  final _incoming = <int, _Incoming>{};
  final _messages = StreamController<Map<String, Object?>>.broadcast();
  final _closed = Completer<void>();

  /// Messages that are neither requests nor replies (events, status).
  Stream<Map<String, Object?>> get messages => _messages.stream;

  /// Completes (with an error) when the connection ends.
  Future<void> get done => _closed.future;

  bool get isOpen => _error == null;

  void _touch() {
    _idle?.cancel();
    if (_error != null) return;
    _idle = Timer(idleTimeout, () {
      _fail(const DeviceError(DeviceProblem.lost, 'timeout'));
    });
  }

  void _write(Frame f) {
    try {
      link.write(f.encode());
    } on Object catch (e) {
      _fail(e);
    }
  }

  /// Sends message [m] (no reply expected).
  void send(Map<String, Object?> m) => _write(_encode(m));

  /// Sends [m], encoded in a background isolate: requests and replies,
  /// which may carry a whole library.
  Future<void> _sendInBackground(Map<String, Object?> m) async {
    final f = await Isolate.run(() => _encode(m));
    if (_error == null) _write(f);
  }

  /// Sends [m] and waits for the other device's reply. Throws a
  /// [DeviceError] if it reports one.
  Future<Map<String, Object?>> request(
    Map<String, Object?> m, {
    Duration? timeout,
  }) async {
    if (_error case final e?) throw e;
    final id = _nextId++;
    final c = Completer<Map<String, Object?>>();
    _replies[id] = c;
    // The connection may end while [m] is still being encoded, before anyone
    // waits for the reply.
    c.future.ignore();
    await _sendInBackground({...m, 'rq': id});
    final r = await (timeout == null ? c.future : c.future.timeout(timeout));
    if (r['t'] == 'error') {
      throw DeviceError(DeviceProblem.failed, r['message'] as String? ?? '');
    }
    return r;
  }

  /// Receives the other device's file [hash] into [dest]. [onBytes] hears
  /// how much has arrived.
  Future<void> fetchFile(
    String hash,
    File dest, {
    void Function(int bytes)? onBytes,
  }) async {
    if (_error case final e?) throw e;
    final id = _nextId++;
    final sink = dest.openWrite();
    final incoming = _Incoming(sink, onBytes);
    _incoming[id] = incoming;
    final c = Completer<Map<String, Object?>>();
    _replies[id] = c;
    send({'t': 'file', 'h': hash, 'rq': id});
    try {
      final r = await c.future;
      await incoming.drain();
      if (r['t'] == 'error') {
        throw DeviceError(DeviceProblem.failed, r['message'] as String? ?? '');
      }
    } finally {
      _incoming.remove(id);
      await sink.close();
    }
  }

  void _frame(Frame f) {
    switch (f.type) {
      case FrameType.json:
        _message(utf8.decode(f.payload));
      case FrameType.gzJson when f.payload.length > 256 * 1024:
        // A whole library: unpacked and read off the screen's isolate.
        final p = f.payload;
        unawaited(
          Isolate.run(() => _decode(p)).then(
            _dispatch,
            onError: (Object e) => _fail(FormatException('Bad message: $e')),
          ),
        );
      case FrameType.gzJson:
        _message(utf8.decode(gzip.decode(f.payload)));
      case FrameType.chunk:
        final id = ByteData.sublistView(f.payload).getUint32(0);
        _incoming[id]?.add(Uint8List.sublistView(f.payload, 4));
    }
  }

  void _message(String text) {
    final Map<String, Object?> m;
    try {
      m = (jsonDecode(text) as Map).cast();
    } on Object catch (e) {
      _fail(FormatException('Bad message: $e'));
      return;
    }
    _dispatch(m);
  }

  void _dispatch(Map<String, Object?> m) {
    if (m['re'] case final int id) {
      _replies.remove(id)?.complete(m);
      return;
    }
    if (m['rq'] case final int id) {
      unawaited(_answer(id, m));
      return;
    }
    _messages.add(m);
  }

  Future<void> _answer(int id, Map<String, Object?> m) async {
    try {
      if (m['t'] == 'file') {
        await _sendFile(id, m['h'] as String? ?? '');
        return;
      }
      final handler = onRequest;
      final r = handler == null ? null : await handler(m);
      await _sendInBackground({...?r, 're': id});
    } on Object catch (e) {
      send({'re': id, 't': 'error', 'message': '$e'});
    }
  }

  Future<void> _sendFile(int id, String hash) async {
    final f = await onFile?.call(hash);
    if (f == null || !f.existsSync()) {
      send({'re': id, 't': 'error', 'message': 'No such file'});
      return;
    }
    final head = ByteData(4)..setUint32(0, id);
    var sent = 0;
    await for (final piece in f.openRead()) {
      for (var at = 0; at < piece.length; at += 64 * 1024) {
        final end = at + 64 * 1024 < piece.length
            ? at + 64 * 1024
            : piece.length;
        final payload = Uint8List(4 + end - at)
          ..setRange(0, 4, head.buffer.asUint8List())
          ..setRange(4, 4 + end - at, piece, at);
        _write(Frame(FrameType.chunk, payload));
        sent += end - at;
        if (sent % (1024 * 1024) < 64 * 1024) await link.flush();
      }
      if (_error case final e?) throw e;
    }
    await link.flush();
    send({'re': id, 't': 'fileEnd', 'size': sent});
  }

  void _fail(Object e) {
    if (_error != null) return;
    _error = e;
    _keepAlive.cancel();
    _idle?.cancel();
    for (final c in _replies.values) {
      if (!c.isCompleted) c.completeError(e);
    }
    _replies.clear();
    if (!_closed.isCompleted) _closed.completeError(e);
    unawaited(_messages.close());
  }

  /// Ends the connection.
  Future<void> close() async {
    _fail(const DeviceError(DeviceProblem.lost, 'closed'));
    await _sub.cancel();
    await link.close();
  }
}

/// A file arriving in pieces.
class _Incoming {
  _Incoming(this.sink, this.onBytes);

  final IOSink sink;
  final void Function(int bytes)? onBytes;
  int _bytes = 0;

  void add(Uint8List bytes) {
    sink.add(bytes);
    _bytes += bytes.length;
    onBytes?.call(_bytes);
  }

  Future<void> drain() => sink.flush();
}

/// [m] as a frame: JSON, gzipped when large.
Frame _encode(Map<String, Object?> m) {
  final bytes = utf8.encode(jsonEncode(m));
  return bytes.length > 64 * 1024
      ? Frame(FrameType.gzJson, Uint8List.fromList(gzip.encode(bytes)))
      : Frame(FrameType.json, bytes);
}

/// A gzipped JSON message.
Map<String, Object?> _decode(Uint8List payload) =>
    (jsonDecode(utf8.decode(gzip.decode(payload))) as Map).cast();
