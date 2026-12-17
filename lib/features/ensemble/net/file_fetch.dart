import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/known_problem.dart';
import '../../sync/local/fingerprints.dart';
import 'ensemble_finder.dart';

/// Why a file didn't come.
enum FetchFailure {
  /// The leader has as many transfers as it does at once: try again soon.
  busy,

  /// The leader doesn't share that file (any more).
  refused,

  /// The connection broke or went quiet. What came stays, and the next try
  /// goes on from there.
  broken,

  /// It came, but isn't the file it should be: thrown away.
  damaged,
}

class FetchException implements KnownProblem {
  const FetchException(this.why);
  final FetchFailure why;

  @override
  String toString() => 'File not fetched: ${why.name}';
}

/// Fetches one shared file from the leader, over a connection of its own so
/// page turns never wait behind it: one line asks for it (`file`, with the
/// player's [token], the fingerprint and where to go on from), one line
/// answers, then come the bytes.
class FileFetch {
  FileFetch({
    required this.spot,
    required this.token,
    required this.hash,
    required this.size,
    required this.part,
    required this.connect,
    required this.quiet,
  });

  final EnsembleSpot spot;
  final String token;
  final String hash;
  final int size;

  /// Where it's written while it comes in. What's there already is kept.
  final File part;
  final Duration connect;

  /// Nothing for this long: the connection is taken for broken.
  final Duration quiet;

  Socket? _socket;
  bool _stopped = false;

  /// Stops; what came stays for a later try.
  void stop() {
    _stopped = true;
    _socket?.destroy();
  }

  /// Completes once [part] holds the whole file, checked. Throws
  /// [FetchException], or a [FileSystemException] when it can't be
  /// written.
  Future<void> run() async {
    await part.parent.create(recursive: true);
    final out = await part.open(mode: FileMode.append);
    try {
      var have = await out.length();
      if (have > size) {
        await out.truncate(0);
        have = 0;
      }
      if (have < size) await _receive(out, have);
    } finally {
      await out.close();
    }
    if (await hashFile(part) != hash) {
      await part.delete();
      throw const FetchException(FetchFailure.damaged);
    }
  }

  Future<void> _receive(RandomAccessFile out, int from) async {
    final Socket s;
    try {
      s = await Socket.connect(spot.address, spot.port, timeout: connect);
    } on Object {
      throw const FetchException(FetchFailure.broken);
    }
    _socket = s;
    unawaited(s.done.then<void>((_) {}, onError: (Object _) {}));
    var have = from;
    try {
      if (_stopped) throw const FetchException(FetchFailure.broken);
      s.write(
        '${jsonEncode({'t': 'file', 'token': token, 'h': hash, 'from': from})}'
        '\n',
      );
      final head = BytesBuilder();
      var begun = false;
      await for (final chunk in s.timeout(quiet)) {
        var bytes = chunk;
        if (!begun) {
          final end = bytes.indexOf(10);
          head.add(end < 0 ? bytes : Uint8List.sublistView(bytes, 0, end));
          if (end < 0) continue;
          _check(head.takeBytes());
          begun = true;
          bytes = Uint8List.sublistView(bytes, end + 1);
        }
        if (bytes.isEmpty) continue;
        // (More than there should be can only be damaged: the check tells.)
        if (have + bytes.length > size) {
          bytes = Uint8List.sublistView(bytes, 0, size - have);
        }
        // Waited for, so a slow disk slows the sender instead of filling
        // the memory.
        await out.writeFrom(bytes);
        have += bytes.length;
        if (have == size) break;
      }
      if (have < size) throw const FetchException(FetchFailure.broken);
    } on FetchException {
      rethrow;
    } on FileSystemException {
      rethrow;
    } on Object {
      throw const FetchException(FetchFailure.broken);
    } finally {
      s.destroy();
      _socket = null;
    }
  }

  void _check(List<int> line) {
    final j = jsonDecode(utf8.decode(line));
    if (j is Map && j['t'] == 'file') return;
    throw FetchException(
      j is Map && j['t'] == 'busy' ? FetchFailure.busy : FetchFailure.refused,
    );
  }
}

/// Whether [e] says the device's storage is full.
bool isFull(FileSystemException e) => Platform.isWindows
    ? const {39, 112}.contains(e.osError?.errorCode)
    : e.osError?.errorCode == 28;
