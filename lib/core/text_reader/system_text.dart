import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

@Native<Pointer<Utf8> Function(Pointer<Uint8>, Int32, Int32)>(
  symbol: 'encore_text_read',
)
external Pointer<Utf8> _read(Pointer<Uint8> gray, int width, int height);

@Native<Void Function(Pointer<Utf8>)>(symbol: 'encore_text_free')
external void _free(Pointer<Utf8> text);

/// The words in a picture, read by Windows, iPadOS or macOS itself (see
/// native/text_reader/text_reader.h); null when it can't. Takes a moment:
/// for an isolate.
String? readSystemText(Uint8List gray, int width, int height) {
  final pixels = malloc<Uint8>(gray.length);
  try {
    pixels.asTypedList(gray.length).setAll(0, gray);
    final text = _read(pixels, width, height);
    if (text == nullptr) return null;
    try {
      return text.toDartString();
    } finally {
      _free(text);
    }
  } finally {
    malloc.free(pixels);
  }
}
