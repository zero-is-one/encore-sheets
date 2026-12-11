import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Where one stored file's bytes sit in a backup.
class MsbBlob {
  const MsbBlob(this.offset, this.length);

  final int offset;
  final int length;
}

/// One stored file a song section holds, in order: a score file or an
/// audio track ([audio]), by its row id and the path the library knew it by.
typedef MsbSlot = ({bool audio, int rowId, String path});

/// The slots song [songId] has, as the backup's own database lists them.
/// [strictAudio]: only audio rows MobileSheets' restore reads (see
/// [indexMsb]).
typedef MsbSlotsOf = List<MsbSlot> Function(int songId, {bool strictAudio});

/// A file that isn't a MobileSheets backup, or is damaged before its
/// library.
class MsbFormatException implements Exception {
  const MsbFormatException(this.message);

  final String message;

  @override
  String toString() => 'MsbFormatException: $message';
}

/// What a first pass over a backup finds: its settings and custom stamps,
/// the library database (written to a temporary file), and where each
/// song file and audio track is, without reading their bytes.
class MsbIndex {
  MsbIndex({
    required this.version,
    required this.databasePath,
    this.settings = const {},
    this.stamps = const {},
  });

  final int version;

  /// The library database, extracted.
  final String databasePath;

  /// Preference files by name (XML), kept for `storage_dir`.
  final Map<String, String> settings;

  /// Custom stamp images by file name.
  final Map<String, MsbBlob> stamps;

  /// Score files (Files.Id) and audio tracks (AudioFiles.Id) with bytes,
  /// shared copies resolved.
  final files = <int, MsbBlob>{};
  final audio = <int, MsbBlob>{};

  /// Rows whose file the backup doesn't hold (missing on the device when
  /// it was made, or audio left out).
  final missingFiles = <int>{};
  final missingAudio = <int>{};

  /// Songs whose section couldn't be read (the count of files didn't add
  /// up), and whether the file ends early.
  final unreadSongs = <int>{};
  var truncated = false;

  /// The folder that held the library on the device ('' : not said).
  String get storageDir {
    for (final name in ['default', 'not_included']) {
      final xml = settings[name];
      if (xml == null) continue;
      final m = RegExp(r'<string name="storage_dir">([^<]*)</string>')
          .firstMatch(xml);
      if (m != null) return _unescape(m.group(1)!);
    }
    return '';
  }
}

String _unescape(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');

const _magicBase = 1234567890;
const _songMarker = 1287706427353294236;

/// Reads [path]'s header and library database (into [databasePath]),
/// then, once [openDatabase] has opened that file and returned how to list
/// a song's slots, walks every song section noting where its files are.
/// Never reads the files themselves. Throws [MsbFormatException].
Future<MsbIndex> indexMsb(
  String path, {
  required String databasePath,
  required Future<MsbSlotsOf> Function(String databasePath) openDatabase,
  bool Function()? cancelled,
}) async {
  final f = await File(path).open();
  try {
    final r = _Reader(f, await f.length());
    final version = await r.int32() - _magicBase;
    if (version < 1 || version > 5) {
      throw MsbFormatException(
        version == 0 ? 'version 0 backups are not supported' : 'not a backup',
      );
    }
    final settings = <String, String>{};
    if (version >= 3) {
      final count = await r.int32();
      if (count < 0 || count > 1000) throw const MsbFormatException('header');
      for (var i = 0; i < count; i++) {
        final name = await r.utf();
        final n = await r.int64();
        if (n > 0) {
          settings[name] = utf8.decode(await r.bytes(n), allowMalformed: true);
        }
      }
    }
    if (version >= 4) await r.skipBlob(); // user filters
    final stamps = <String, MsbBlob>{};
    if (version >= 5) {
      await r.skipBlob(); // annotation favorites
      await r.skipBlob(); // stamp lists
      final count = await r.int32();
      if (count < 0 || count > 100000) throw const MsbFormatException('stamps');
      for (var i = 0; i < count; i++) {
        final name = (await r.utf()).split(RegExp(r'[/\\]')).last;
        final blob = await r.blob();
        if (blob != null) stamps[name] = blob;
      }
    }
    final db = await r.blob();
    if (db == null) throw const MsbFormatException('no library');
    await r.copyTo(db, databasePath);
    final index = MsbIndex(
      version: version,
      databasePath: databasePath,
      settings: settings,
      stamps: stamps,
    );
    final slotsOf = await openDatabase(databasePath);
    await _walkSongs(r, index, slotsOf, cancelled);
    return index;
  } on FileSystemException {
    throw const MsbFormatException('unreadable');
  } finally {
    await f.close();
  }
}

Future<void> _walkSongs(
  _Reader r,
  MsbIndex index,
  MsbSlotsOf slotsOf,
  bool Function()? cancelled,
) async {
  final firstCopy = <String, MsbBlob>{};
  final version = index.version;
  while (r.position < r.length) {
    if (cancelled?.call() ?? false) return;
    if (version >= 2) {
      if (r.length - r.position < 8) break;
      final head = await r.int64();
      if (head == -1) return;
      if (head != _songMarker) {
        // Lost our place: find the next song.
        if (!await r.seekMarker()) break;
        continue;
      }
    }
    if (r.length - r.position < 8) {
      index.truncated = true;
      return;
    }
    final songId = await r.int64();
    final start = r.position;
    var slots = slotsOf(songId, strictAudio: false);
    if (!await _fits(r, slots.length, version)) {
      await r.seek(start);
      slots = slotsOf(songId, strictAudio: true);
      if (!await _fits(r, slots.length, version)) {
        index.unreadSongs.add(songId);
        await r.seek(start);
        if (version < 2 || !await r.seekMarker()) {
          index.truncated = r.position >= r.length;
          return;
        }
        continue;
      }
    }
    await r.seek(start);
    for (final slot in slots) {
      final blob = await r.blob();
      final known = blob ?? firstCopy[slot.path];
      if (blob != null) firstCopy.putIfAbsent(slot.path, () => blob);
      final (found, missing) = slot.audio
          ? (index.audio, index.missingAudio)
          : (index.files, index.missingFiles);
      if (known != null) {
        found[slot.rowId] = known;
      } else {
        missing.add(slot.rowId);
      }
    }
  }
  if (version >= 2) index.truncated = true;
}

/// Whether [count] blobs fit from here and the next thing is a song, the
/// end marker or the end of the file.
Future<bool> _fits(_Reader r, int count, int version) async {
  try {
    for (var i = 0; i < count; i++) {
      if (r.length - r.position < 8) return false;
      final n = await r.int64();
      if (n < 0 || n > r.length - r.position) return false;
      if (n > 0) await r.seek(r.position + n);
    }
    if (r.position == r.length) return true;
    if (version < 2) return true;
    if (r.length - r.position < 8) return false;
    final next = await r.int64();
    return next == _songMarker || next == -1;
  } on MsbFormatException {
    return false;
  }
}

/// Big-endian reads over a file, tracking the position.
class _Reader {
  _Reader(this.f, this.length);

  final RandomAccessFile f;
  final int length;
  int position = 0;

  Future<Uint8List> bytes(int n) async {
    if (n < 0 || n > length - position) {
      throw const MsbFormatException('ends early');
    }
    final b = await f.read(n);
    if (b.length != n) throw const MsbFormatException('ends early');
    position += n;
    return b;
  }

  Future<void> seek(int to) async {
    await f.setPosition(to);
    position = to;
  }

  Future<int> int32() async => ByteData.sublistView(await bytes(4)).getInt32(0);

  Future<int> int64() async => ByteData.sublistView(await bytes(8)).getInt64(0);

  /// Java's writeUTF: a 2-byte length, then modified UTF-8.
  Future<String> utf() async {
    final n = ByteData.sublistView(await bytes(2)).getUint16(0);
    return decodeModifiedUtf8(await bytes(n));
  }

  /// A length-prefixed blob's place, skipped over (null when empty).
  Future<MsbBlob?> blob() async {
    final n = await int64();
    if (n <= 0) return null;
    if (n > length - position) throw const MsbFormatException('ends early');
    final at = MsbBlob(position, n);
    await seek(position + n);
    return at;
  }

  Future<void> skipBlob() => blob();

  /// Writes [blob]'s bytes to [path], in pieces.
  Future<void> copyTo(MsbBlob blob, String path) async {
    final back = position;
    await seek(blob.offset);
    final out = await File(path).open(mode: FileMode.write);
    try {
      var left = blob.length;
      while (left > 0) {
        final chunk = await f.read(left < 1 << 20 ? left : 1 << 20);
        if (chunk.isEmpty) throw const MsbFormatException('ends early');
        await out.writeFrom(chunk);
        left -= chunk.length;
      }
    } finally {
      await out.close();
    }
    await seek(back);
  }

  /// Moves to the next song marker after here; false at the end.
  Future<bool> seekMarker() async {
    final marker = ByteData(8)..setInt64(0, _songMarker);
    final pattern = marker.buffer.asUint8List();
    var tail = <int>[];
    while (position < length) {
      final start = position - tail.length;
      final chunk = [
        ...tail,
        ...await bytes((length - position).clamp(0, 1 << 16)),
      ];
      for (var i = 0; i + 8 <= chunk.length; i++) {
        var hit = true;
        for (var j = 0; j < 8; j++) {
          if (chunk[i + j] != pattern[j]) {
            hit = false;
            break;
          }
        }
        if (hit) {
          await seek(start + i);
          return true;
        }
      }
      tail = chunk.sublist(chunk.length < 7 ? 0 : chunk.length - 7);
    }
    return false;
  }
}

/// Java's modified UTF-8: NUL as C0 80, characters past U+FFFF as two
/// 3-byte surrogates.
String decodeModifiedUtf8(List<int> b) {
  final units = <int>[];
  var i = 0;
  while (i < b.length) {
    final c = b[i];
    if (c < 0x80) {
      units.add(c);
      i += 1;
    } else if (c & 0xE0 == 0xC0 && i + 1 < b.length) {
      units.add(((c & 0x1F) << 6) | (b[i + 1] & 0x3F));
      i += 2;
    } else if (c & 0xF0 == 0xE0 && i + 2 < b.length) {
      units.add(
        ((c & 0x0F) << 12) | ((b[i + 1] & 0x3F) << 6) | (b[i + 2] & 0x3F),
      );
      i += 3;
    } else {
      units.add(0xFFFD);
      i += 1;
    }
  }
  return String.fromCharCodes(units);
}

/// Reads [blob]'s bytes from the backup at [path].
Future<Uint8List> readMsbBlob(String path, MsbBlob blob) async {
  final f = await File(path).open();
  try {
    await f.setPosition(blob.offset);
    final b = await f.read(blob.length);
    if (b.length != blob.length) throw const MsbFormatException('ends early');
    return b;
  } finally {
    await f.close();
  }
}

/// Copies [blob] from the backup at [path] to the file [to], in pieces.
Future<void> copyMsbBlob(String path, MsbBlob blob, String to) async {
  final f = await File(path).open();
  try {
    await _Reader(f, await f.length()).copyTo(blob, to);
  } finally {
    await f.close();
  }
}
