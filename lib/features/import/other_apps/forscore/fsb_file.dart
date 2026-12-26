import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// The two kinds of forScore backup file, told apart by their header.
/// Both hold their files the same way.
enum FsbKind {
  /// `<--4SBV02-->`: a backup.
  backup,

  /// `<--4SBV03-->`: an archive.
  archive,
}

const _headers = {
  '<--4SBV02-->': FsbKind.backup,
  '<--4SBV03-->': FsbKind.archive,
};
const _headerLength = 12;
const _lengthField = 16;

/// A file that isn't a forScore backup.
class FsbFormatException implements Exception {
  const FsbFormatException(this.message);

  final String message;

  @override
  String toString() => 'FsbFormatException: $message';
}

/// One stored file: its name and where its bytes sit in the backup
/// ([length] is the stored size, usually compressed).
class FsbRecord {
  const FsbRecord({
    required this.name,
    required this.path,
    required this.offset,
    required this.length,
  });

  /// The name as stored.
  final String name;

  /// [name] as a safe relative path ('/' between folders), or null when
  /// it would leave the folder it's written to (`..`, a drive letter).
  final String? path;
  final int offset;
  final int length;

  /// The last part of the path.
  String get fileName => (path ?? name).split('/').last;
}

/// What a first pass over a backup finds, without reading any file's
/// bytes.
class FsbIndex {
  FsbIndex(this.kind);

  final FsbKind kind;
  final records = <FsbRecord>[];

  /// Records whose name couldn't be read (not UTF-8), skipped.
  var unreadNames = 0;

  /// The file ends early or a length can't be read: nothing after that
  /// point can be found.
  var damaged = false;
}

/// Lists the files in the backup at [path], reading only each record's
/// lengths and name. Throws [FsbFormatException] for a file that isn't a
/// forScore backup.
Future<FsbIndex> indexFsb(String path, {bool Function()? cancelled}) async {
  final f = await File(path).open();
  try {
    final size = await f.length();
    final header = await f.read(_headerLength);
    final kind = _headers[latin1.decode(header, allowInvalid: true)];
    if (kind == null) throw const FsbFormatException('unknown header');
    final index = FsbIndex(kind);
    var at = _headerLength;
    while (at < size) {
      if (cancelled?.call() ?? false) break;
      final first = await f.read(_lengthField);
      // Blank padding at the end, like the end of the file, ends the list.
      if (first.every((b) => b == 0x20 || b == 0 || b == 0x0a || b == 0x0d)) {
        break;
      }
      final nameLength = parseFsbLength(first);
      final dataLength = parseFsbLength(await f.read(_lengthField));
      if (nameLength == null || dataLength == null) {
        index.damaged = true;
        break;
      }
      final offset = at + 2 * _lengthField + nameLength;
      if (offset + dataLength > size) {
        index.damaged = true;
        break;
      }
      final String name;
      try {
        name = utf8.decode(await f.read(nameLength));
      } on FormatException {
        index.unreadNames++;
        at = offset + dataLength;
        await f.setPosition(at);
        continue;
      }
      index.records.add(
        FsbRecord(
          name: name,
          path: fsbSafePath(name),
          offset: offset,
          length: dataLength,
        ),
      );
      at = offset + dataLength;
      await f.setPosition(at);
    }
    return index;
  } finally {
    await f.close();
  }
}

/// A 16-byte length field: a decimal number padded with spaces. Null if
/// it's short, empty or not a number.
int? parseFsbLength(List<int> field) {
  if (field.length != _lengthField) return null;
  final text = latin1
      .decode(field, allowInvalid: true)
      .replaceAll(RegExp('^[ \t\r\n\u0000]+|[ \t\r\n\u0000]+\$'), '');
  final digits = text.startsWith('+') ? text.substring(1) : text;
  if (!RegExp(r'^\d{1,15}$').hasMatch(digits)) return null;
  return int.parse(digits);
}

/// [name] as a relative path inside whatever folder it's written to, or
/// null when it can't be (a `..` part, a drive's folder, nothing left).
/// A leading slash is dropped. A colon in a file's name ("Suite: Air.pdf")
/// is fine on the iPad, so files aren't written under their own names.
String? fsbSafePath(String name) {
  final parts = [
    for (final p in name.replaceAll(r'\', '/').split('/'))
      if (p.isNotEmpty && p != '.') p,
  ];
  if (parts.isEmpty ||
      parts.contains('..') ||
      RegExp(r'^[A-Za-z]:$').hasMatch(parts.first)) {
    return null;
  }
  return parts.join('/');
}

/// How a record's bytes are stored, from their first two bytes.
enum FsbPacking { gzip, zlib, raw }

FsbPacking fsbPackingOf(List<int> head) {
  if (head.length < 2) return FsbPacking.raw;
  if (head[0] == 0x1f && head[1] == 0x8b) return FsbPacking.gzip;
  if (head[0] == 0x78 && (head[0] << 8 | head[1]) % 31 == 0) {
    return FsbPacking.zlib;
  }
  return FsbPacking.raw;
}

/// [record]'s bytes from the backup at [path], unpacked as they stream.
/// Ends with a [FormatException] when compressed data is damaged.
Stream<List<int>> fsbData(String path, FsbRecord record) async* {
  final file = File(path);
  final end = record.offset + record.length;
  final f = await file.open();
  final List<int> head;
  try {
    await f.setPosition(record.offset);
    head = await f.read(record.length < 2 ? record.length : 2);
  } finally {
    await f.close();
  }
  final stored = file.openRead(record.offset, end);
  yield* switch (fsbPackingOf(head)) {
    FsbPacking.gzip => stored.transform(gzip.decoder),
    FsbPacking.zlib => stored.transform(zlib.decoder),
    FsbPacking.raw => stored,
  };
}

/// [record]'s bytes, unpacked, all at once.
Future<Uint8List> readFsbRecord(String path, FsbRecord record) async {
  final out = BytesBuilder(copy: false);
  await for (final chunk in fsbData(path, record)) {
    out.add(chunk);
  }
  return out.takeBytes();
}

/// The first [count] unpacked bytes of [record] (fewer if it's shorter),
/// without unpacking the rest.
Future<Uint8List> readFsbHead(
  String path,
  FsbRecord record, [
  int count = 1024,
]) async {
  final out = BytesBuilder(copy: false);
  await for (final chunk in fsbData(path, record)) {
    out.add(chunk);
    if (out.length >= count) break;
  }
  final bytes = out.takeBytes();
  return bytes.length > count ? Uint8List.sublistView(bytes, 0, count) : bytes;
}

/// Writes [record], unpacked, to the file at [dest] without holding it in
/// memory.
Future<void> copyFsbRecord(String path, FsbRecord record, String dest) async {
  final sink = File(dest).openWrite();
  try {
    await sink.addStream(fsbData(path, record));
  } finally {
    await sink.close();
  }
}

/// Whether [head] (a file's first bytes) is a PDF: `%PDF-` within the
/// first 1024 bytes.
bool looksLikePdf(List<int> head) {
  const magic = [0x25, 0x50, 0x44, 0x46, 0x2d];
  final last = (head.length < 1024 ? head.length : 1024) - magic.length;
  outer:
  for (var i = 0; i <= last; i++) {
    for (var j = 0; j < magic.length; j++) {
      if (head[i + j] != magic[j]) continue outer;
    }
    return true;
  }
  return false;
}
