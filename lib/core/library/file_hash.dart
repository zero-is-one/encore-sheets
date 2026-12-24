import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';

/// SHA-1 of [f], read as a stream (large files never sit in memory whole);
/// a large one is hashed in a background isolate.
Future<String> hashFile(File f) async {
  final path = f.path;
  if (await f.length() < _hashHere) return _hash(path);
  return Isolate.run(() => _hash(path));
}

/// Files smaller than this are hashed on the calling isolate (quicker
/// than starting another).
const _hashHere = 256 * 1024;

Future<String> _hash(String path) async =>
    (await sha1.bind(_chunks(path)).first).toString();

/// The bytes of the file at [path]. Not `openRead`: when reading fails
/// (the file is locked, or the disk damaged) its stream never ends.
Stream<List<int>> _chunks(String path) async* {
  final f = await File(path).open();
  try {
    while (true) {
      final bytes = await f.read(_hashHere);
      if (bytes.isEmpty) return;
      yield bytes;
    }
  } finally {
    await f.close();
  }
}

/// SHA-1 of [bytes].
String hashBytes(List<int> bytes) => sha1.convert(bytes).toString();
