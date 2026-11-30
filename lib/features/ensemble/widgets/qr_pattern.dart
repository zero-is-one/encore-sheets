import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:zxing2/qrcode.dart';

/// The link a session's QR code holds.
String ensembleLink(String code) => 'encore://ensemble/$code';

/// The session code in a scanned [text] (the link or the bare code).
String? ensembleCodeIn(String text) {
  final m = RegExp(r'^(?:ENCORE://ENSEMBLE/)?([A-Z0-9]{4})$')
      .firstMatch(text.trim().toUpperCase());
  return m?[1];
}

/// A QR code of [data], dark on white.
class QrPattern extends StatelessWidget {
  const QrPattern({required this.data, this.size = 148, super.key});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: CustomPaint(painter: QrPainter(data)),
    );
  }
}

/// Paints the QR code of [data].
class QrPainter extends CustomPainter {
  QrPainter(this.data) : cells = _cells(data);

  final String data;

  /// Dark modules, row by row.
  final List<List<bool>> cells;

  static List<List<bool>> _cells(String data) {
    final m = Encoder.encode(data, ErrorCorrectionLevel.m).matrix!;
    return [
      for (var y = 0; y < m.height; y++)
        [for (var x = 0; x < m.width; x++) m.get(x, y) == 1],
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / cells.length;
    final paint = Paint()..color = const Color(0xFF111111);
    for (final (y, row) in cells.indexed) {
      for (final (x, dark) in row.indexed) {
        if (dark) {
          canvas.drawRect(
            Rect.fromLTWH(x * cell, y * cell, cell + 0.5, cell + 0.5),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(QrPainter old) => old.data != data;
}

/// The text of the QR code in [photo], or null if none is found.
String? readQr(Uint8List photo) {
  final decoded = img.decodeImage(photo);
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded);
  if (image.width > 1200) image = img.copyResize(image, width: 1200);
  final pixels = image
      .convert(numChannels: 4)
      .getBytes(order: img.ChannelOrder.abgr)
      .buffer
      .asInt32List();
  final source = RGBLuminanceSource(image.width, image.height, pixels);
  for (final bitmap in [
    BinaryBitmap(HybridBinarizer(source)),
    BinaryBitmap(GlobalHistogramBinarizer(source)),
  ]) {
    try {
      return QRCodeReader().decode(bitmap).text;
    } on Object {
      // Try the next binarizer.
    }
  }
  return null;
}
