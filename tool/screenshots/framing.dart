import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/core/theme/encore_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:path_drawing/path_drawing.dart';

/// A store picture: the title, with the app's screen in a frame below it.
class TitledFrame {
  TitledFrame(this.size, {required int titleLines})
    : _titleHeight = size.height * (titleLines > 1 ? 0.155 : 0.13);

  final Size size;
  final double _titleHeight;

  double get _margin => size.shortestSide * 0.045;

  /// What the app is drawn smaller by.
  double get scale => (size.height - _titleHeight - _margin) / size.height;

  /// The app's part of the picture, in whole pixels.
  Size get screen => Size(
    (size.width * scale).roundToDouble(),
    (size.height * scale).roundToDouble(),
  );

  ui.Image draw(ui.Image app, String title) {
    // Rounding may add a pixel, which the frame cuts off.
    assert(app.width - screen.width <= 1 && app.height - screen.height <= 1);
    return _picture(size, (canvas) {
      final place =
          Offset(
            ((size.width - screen.width) / 2).roundToDouble(),
            _titleHeight.roundToDouble(),
          ) &
          screen;
      _backdrop(canvas, size, Offset(size.width / 2, place.top));
      _appScreen(canvas, app, place, size.shortestSide * 0.022);
      final wide = size.width > size.height;
      final text = _text(
        // A word joiner, so a line never ends at a hyphen.
        title.replaceAll('-', '-\u2060'),
        EncoreText.serif(
          size: wide ? size.height * 0.062 : size.width * 0.083,
          weight: FontWeight.w500,
          color: EncoreColors.paperWhite,
          height: 1.08,
        ),
        // Two lines of about the same length, not one word left over.
        maxWidth: size.width * (wide ? 0.9 : 0.84),
        balanced: true,
      );
      text.paint(
        canvas,
        Offset((size.width - text.width) / 2, (_titleHeight - text.height) / 2),
      );
    });
  }
}

/// Google Play's banner: the logo and name beside the app.
abstract final class FeatureGraphic {
  static const size = Size(1024, 500);

  /// The app's part, running off the right and bottom edges.
  static const screen = Size(700, 490);
  static const ratio = 0.7;

  static ui.Image draw(ui.Image app) => _picture(size, (canvas) {
    const place = Offset(452, 62);
    _backdrop(canvas, size, const Offset(640, 120));
    _appScreen(canvas, app, place & screen, 18);
    const left = 64.0;
    _logo(canvas, const Rect.fromLTWH(left, 112, 84, 78));
    final name = _text(
      'Encore\nSheets',
      EncoreText.serif(
        size: 76,
        weight: FontWeight.w500,
        color: EncoreColors.paperWhite,
        height: 0.95,
      ),
      maxWidth: 360,
    )..paint(canvas, const Offset(left, 208));
    _text(
      'Your sheet music,\nready on stage',
      EncoreText.sans(size: 24, color: EncoreColors.white(0.75), height: 1.35),
      maxWidth: 360,
    ).paint(canvas, Offset(left, 208 + name.height + 18));
  });
}

ui.Image _picture(Size size, void Function(Canvas canvas) paint) {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  return recorder.endRecording().toImageSync(
    size.width.toInt(),
    size.height.toInt(),
  );
}

/// The website's night, with a warm light behind the app at [glow].
void _backdrop(Canvas canvas, Size size, Offset glow) {
  final all = Offset.zero & size;
  canvas
    ..drawRect(all, Paint()..color = EncoreColors.night)
    ..drawRect(
      all,
      Paint()
        ..shader = ui.Gradient.radial(
          glow,
          size.longestSide * 0.55,
          [
            EncoreColors.amber.withValues(alpha: 0.34),
            EncoreColors.amber.withValues(alpha: 0.12),
            EncoreColors.amber.withValues(alpha: 0),
          ],
          const [0, 0.45, 1],
        ),
    );
}

void _appScreen(Canvas canvas, ui.Image app, Rect place, double radius) {
  final frame = RRect.fromRectAndRadius(place, Radius.circular(radius));
  final line = max(2, radius * 0.12).toDouble();
  canvas
    ..drawRRect(
      frame,
      Paint()
        ..color = const Color(0xB3000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius),
    )
    ..save()
    ..clipRRect(frame)
    ..drawImage(app, place.topLeft, Paint())
    ..restore()
    ..drawRRect(
      frame.inflate(line / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = line
        ..color = const Color(0xFF55534F),
    );
}

TextPainter _text(
  String text,
  TextStyle style, {
  required double maxWidth,
  bool balanced = false,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textAlign: balanced ? TextAlign.center : TextAlign.start,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);
  final lines = painter.computeLineMetrics().length;
  if (!balanced || lines == 1) return painter;
  // The narrowest it goes without another line.
  var width = maxWidth;
  while (painter.computeLineMetrics().length == lines) {
    width -= maxWidth * 0.01;
    painter.layout(maxWidth: width);
  }
  return painter..layout(maxWidth: width + maxWidth * 0.01);
}

/// The logo, from its own file, in amber as on the app icon.
void _logo(Canvas canvas, Rect place) {
  final svg = File('assets/brand/logo-on-dark.svg').readAsStringSync();
  String find(String pattern) => RegExp(pattern).firstMatch(svg)!.group(1)!;
  final path = parseSvgPathData(find(' d="([^"]+)"'));
  final move = find(r'translate\(([^)]+)\)').split(RegExp('[ ,]+'));
  final box = find('viewBox="([^"]+)"').split(' ');
  canvas
    ..save()
    ..translate(place.left, place.top)
    ..scale(
      min(
        place.width / double.parse(box[2]),
        place.height / double.parse(box[3]),
      ),
    )
    ..translate(double.parse(move[0]), double.parse(move[1]))
    ..drawPath(path, Paint()..color = EncoreColors.amber)
    ..restore();
}
