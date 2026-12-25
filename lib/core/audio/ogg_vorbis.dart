import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'wav_file.dart';

@Native<Pointer<Void> Function(Pointer<Uint8>, Int)>(symbol: 'encore_ogg_open')
external Pointer<Void> _open(Pointer<Uint8> data, int length);

@Native<Int64 Function(Pointer<Void>)>(symbol: 'encore_ogg_length')
external int _length(Pointer<Void> ogg);

@Native<Int Function(Pointer<Void>)>(symbol: 'encore_ogg_channels')
external int _channels(Pointer<Void> ogg);

@Native<Int Function(Pointer<Void>)>(symbol: 'encore_ogg_rate')
external int _rate(Pointer<Void> ogg);

@Native<Int Function(Pointer<Void>, Int, Pointer<Int16>, Int)>(
  symbol: 'encore_ogg_read',
)
external int _read(
  Pointer<Void> ogg,
  int channels,
  Pointer<Int16> out,
  int count,
);

@Native<Void Function(Pointer<Void>)>(symbol: 'encore_ogg_close')
external void _close(Pointer<Void> ogg);

/// Writes the Ogg Vorbis file [from] as a 16-bit WAV file [to]. Throws a
/// [FormatException] for one it can't read (Opus, or damaged). Takes a
/// moment: for an isolate.
void oggToWav(File from, File to) {
  final file = from.openSync();
  final size = file.lengthSync();
  // As far as its C code counts.
  if (size > 0x7fffffff) {
    file.closeSync();
    throw const FormatException('Too big for Ogg Vorbis');
  }
  final data = malloc<Uint8>(size + 1);
  const room = 32768;
  final out = malloc<Int16>(room);
  var ogg = nullptr.cast<Void>();
  try {
    var at = 0;
    while (at < size) {
      final n = file.readIntoSync(data.asTypedList(size), at);
      if (n <= 0) break;
      at += n;
    }
    ogg = _open(data, at);
    if (ogg == nullptr) throw const FormatException('Not Ogg Vorbis');
    final channels = _channels(ogg);
    final whole = _length(ogg);
    var heard = 0;
    writeWav(
      to,
      channels: channels,
      rate: _rate(ogg),
      bits: 16,
      chunks: () sync* {
        while (true) {
          final n = _read(ogg, channels, out, room);
          if (n <= 0) return;
          heard += n;
          yield Uint8List.sublistView(out.asTypedList(n * channels));
        }
      }(),
    );
    // A damaged spot is skipped, but this is no longer the recording.
    if (heard == 0 || heard < whole ~/ 2) {
      throw const FormatException('Damaged Ogg Vorbis');
    }
  } finally {
    file.closeSync();
    if (ogg != nullptr) _close(ogg);
    malloc
      ..free(out)
      ..free(data);
  }
}
