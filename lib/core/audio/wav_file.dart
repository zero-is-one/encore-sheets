import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Writes [chunks] of samples (little-endian, the channels in turn) as the
/// WAV file [to].
void writeWav(
  File to, {
  required int channels,
  required int rate,
  required int bits,
  required Iterable<Uint8List> chunks,
  bool float = false,
}) {
  final out = to.openSync(mode: FileMode.write);
  try {
    out.writeFromSync(Uint8List(_header));
    var size = 0;
    for (final c in chunks) {
      out.writeFromSync(c);
      size += c.length;
    }
    if (size.isOdd) out.writeByteSync(0);
    final frame = channels * (bits ~/ 8);
    final head = ByteData(_header);
    void tag(int at, String s) {
      for (var i = 0; i < 4; i++) {
        head.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    head.setUint32(4, _header - 8 + size + size % 2, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    head
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, float ? 3 : 1, Endian.little)
      ..setUint16(22, channels, Endian.little)
      ..setUint32(24, rate, Endian.little)
      ..setUint32(28, rate * frame, Endian.little)
      ..setUint16(32, frame, Endian.little)
      ..setUint16(34, bits, Endian.little);
    tag(36, 'data');
    head.setUint32(40, size, Endian.little);
    out
      ..setPositionSync(0)
      ..writeFromSync(head.buffer.asUint8List());
  } finally {
    out.closeSync();
  }
}

const _header = 44;

/// Writes the AIFF (or AIFC) file [from] as a WAV file [to]: the same
/// samples, the other way round. Throws a [FormatException] for one it
/// can't read (compressed, or damaged). Takes a moment: for an isolate.
void aiffToWav(File from, File to) {
  final file = from.openSync();
  try {
    final end = file.lengthSync();
    Uint8List read(int n) {
      final b = file.readSync(n);
      if (b.length < n) throw const FormatException('AIFF cut off');
      return b;
    }

    final form = String.fromCharCodes(read(12));
    if (!form.startsWith('FORM') || !form.substring(8).startsWith('AIF')) {
      throw const FormatException('Not AIFF');
    }
    int? channels, depth, rate, soundAt, soundSize;
    var kind = 'NONE';
    var at = 12;
    while (at + 8 <= end) {
      file.setPositionSync(at);
      final head = ByteData.sublistView(read(8));
      final name = String.fromCharCodes(Uint8List.sublistView(head, 0, 4));
      final size = head.getUint32(4);
      if (name == 'COMM') {
        final c = ByteData.sublistView(read(math.min(size, 22)));
        if (c.lengthInBytes < 18) throw const FormatException('AIFF cut off');
        channels = c.getUint16(0);
        depth = c.getUint16(6);
        // An 80-bit number: its exponent, then its digits.
        final digits = c.getUint32(10);
        rate = (digits * math.pow(2, (c.getUint16(8) & 0x7fff) - 16383 - 31))
            .round();
        if (c.lengthInBytes >= 22) {
          kind = String.fromCharCodes(Uint8List.sublistView(c, 18, 22));
        }
      } else if (name == 'SSND') {
        final skip = ByteData.sublistView(read(8)).getUint32(0);
        soundAt = at + 16 + skip;
        soundSize = size - 8 - skip;
      }
      at += 8 + size + size % 2;
    }
    final float = const {'fl32', 'FL32', 'fl64', 'FL64'}.contains(kind);
    final little = kind == 'sowt';
    if (!float && !little && !const {'NONE', 'twos'}.contains(kind)) {
      throw FormatException('AIFF of the kind $kind');
    }
    if (channels == null ||
        depth == null ||
        rate == null ||
        soundAt == null ||
        soundSize == null ||
        channels < 1 ||
        rate < 1 ||
        depth < 1 ||
        depth > 64) {
      throw const FormatException('AIFF without its sound');
    }
    final bytes = (depth + 7) ~/ 8;
    final frame = bytes * channels;
    // One cut off plays as far as it goes.
    var left = math.min(soundSize, end - soundAt) ~/ frame * frame;
    if (left <= 0) throw const FormatException('AIFF without its sound');
    file.setPositionSync(soundAt);
    writeWav(
      to,
      channels: channels,
      rate: rate,
      bits: bytes * 8,
      float: float,
      chunks: () sync* {
        while (left > 0) {
          final b = file.readSync(math.min(left, frame * 16384));
          if (b.isEmpty) return;
          left -= b.length;
          if (bytes == 1) {
            // WAV counts these from 0, AIFF around it.
            for (var i = 0; i < b.length; i++) {
              b[i] ^= 0x80;
            }
          } else if (!little) {
            for (var i = 0; i + bytes <= b.length; i += bytes) {
              for (var (x, y) = (i, i + bytes - 1); x < y; x++, y--) {
                final v = b[x];
                b[x] = b[y];
                b[y] = v;
              }
            }
          }
          yield b;
        }
      }(),
    );
  } finally {
    file.closeSync();
  }
}
