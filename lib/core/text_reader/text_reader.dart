import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';

import '../error_log.dart';
import 'system_text.dart';
import 'text_word.dart';

/// A page in grays, one byte a pixel (0 is black).
typedef GrayPicture = ({Uint8List gray, int width, int height});

/// Reads the words printed in a picture, on the device itself.
abstract class TextReader {
  const TextReader();

  /// The one in use; tests put their own here.
  static TextReader shared = const DeviceTextReader();

  /// The words in [picture], in no order; null when they can't be read.
  /// [list]: it's lines of text and nothing else, such as a contents page.
  Future<List<TextWord>?> read(GrayPicture picture, {bool list = false});
}

/// The system's own reader, or Tesseract on Android (TextReader.kt).
class DeviceTextReader extends TextReader {
  const DeviceTextReader();

  static const channel = MethodChannel('encore/text_reader');

  @override
  Future<List<TextWord>?> read(GrayPicture picture, {bool list = false}) async {
    final (:gray, :width, :height) = picture;
    try {
      final String? lines;
      if (Platform.isAndroid) {
        lines = await channel.invokeMethod<String>('read', {
          'gray': gray,
          'width': width,
          'height': height,
          'list': list,
        });
      } else if (Platform.isWindows || Platform.isIOS || Platform.isMacOS) {
        lines = await _onIsolate(gray, width, height);
      } else {
        return null;
      }
      return lines == null ? null : parseWords(lines, width);
    } on Object catch (e, stack) {
      ErrorLog.record('reading printed text', e, stack);
      return null;
    }
  }

  static Future<String?> _onIsolate(Uint8List gray, int width, int height) =>
      Isolate.run(() => readSystemText(gray, width, height));
}
