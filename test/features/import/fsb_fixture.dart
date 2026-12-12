import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// How a fixture record's bytes are stored.
enum FsbFixturePacking { gzip, zlib, raw }

/// Builds a forScore backup file (`.4sb`) from the format notes: a
/// 12-byte header, then records of two 16-byte space-padded lengths, the
/// UTF-8 name and the (usually gzip) data.
class FsbFixture {
  FsbFixture({this.header = '<--4SBV03-->'});

  final String header;
  final _out = BytesBuilder();
  late final _started = _start();

  bool _start() {
    _out.add(latin1.encode(header));
    return true;
  }

  /// Adds a record named [name] holding [data].
  void add(
    String name,
    List<int> data, {
    FsbFixturePacking packing = FsbFixturePacking.gzip,
  }) {
    final stored = switch (packing) {
      FsbFixturePacking.gzip => gzip.encode(data),
      FsbFixturePacking.zlib => zlib.encode(data),
      FsbFixturePacking.raw => data,
    };
    addRaw(utf8.encode(name), stored);
  }

  /// Adds a record with [name] and [stored] bytes exactly as given.
  void addRaw(List<int> name, List<int> stored) {
    _started;
    _out
      ..add(latin1.encode(length(name.length)))
      ..add(latin1.encode(length(stored.length)))
      ..add(name)
      ..add(stored);
  }

  /// Adds bytes as they are (to damage the file).
  void addBytes(List<int> bytes) {
    _started;
    _out.add(bytes);
  }

  /// A length field: the number right-aligned in 16 characters.
  static String length(int n) => n.toString().padLeft(16);

  Uint8List bytes() {
    _started;
    return _out.toBytes();
  }

  Future<String> write(Directory dir, [String name = 'Library.4sb']) async {
    final f = File('${dir.path}${Platform.pathSeparator}$name');
    await f.writeAsBytes(bytes());
    return f.path;
  }
}
