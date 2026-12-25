import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'wav_file.dart';

@Native<Pointer<Void> Function(Pointer<Uint8>, Int)>(symbol: 'encore_ogg_open')
external Pointer<Void> _open(Pointer<Uint8> data, int length);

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
  final bytes = from.readAsBytesSync();
  final data = malloc<Uint8>(bytes.length + 1);
  const room = 32768;
  final out = malloc<Int16>(room);
  var ogg = nullptr.cast<Void>();
  try {
    data.asTypedList(bytes.length).setAll(0, bytes);
    ogg = _open(data, bytes.length);
    if (ogg == nullptr) throw const FormatException('Not Ogg Vorbis');
    final channels = _channels(ogg);
    writeWav(
      to,
      channels: channels,
      rate: _rate(ogg),
      bits: 16,
      chunks: () sync* {
        while (true) {
          final n = _read(ogg, channels, out, room);
          if (n <= 0) return;
          yield Uint8List.sublistView(out.asTypedList(n * channels));
        }
      }(),
    );
  } finally {
    if (ogg != nullptr) _close(ogg);
    malloc
      ..free(out)
      ..free(data);
  }
}
