import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';

import '../system_picture.dart';
import 'text_reader.dart';
import 'text_word.dart';

/// A page is read this many pixels along its longer side: about 200 dots an
/// inch for A4, and within what every reader takes.
const _longest = 2400;

/// [page] drawn in grays, for reading; null when it can't be drawn.
Future<GrayPicture?> pictureOfPage(PdfPage page) async {
  final scale = _longest / math.max(page.width, page.height);
  final drawn = await page.render(
    fullWidth: (page.width * scale).roundToDouble(),
    fullHeight: (page.height * scale).roundToDouble(),
    backgroundColor: 0xFFFFFFFF,
    priority: PdfPageRenderPriority.low,
  );
  if (drawn == null) return null;
  final TransferableTypedData pixels;
  final int width, height;
  try {
    pixels = TransferableTypedData.fromList([drawn.pixels]);
    (width, height) = (drawn.width, drawn.height);
  } finally {
    drawn.dispose();
  }
  return _graysOf(pixels, width, height);
}

Future<GrayPicture> _graysOf(
  TransferableTypedData bgra,
  int width,
  int height,
) => Isolate.run(() {
  final px = bgra.materialize().asUint8List();
  final gray = Uint8List(width * height);
  for (var i = 0; i < gray.length; i++) {
    final at = i * 4;
    gray[i] = (px[at] * 29 + px[at + 1] * 150 + px[at + 2] * 77) >> 8;
  }
  return (gray: gray, width: width, height: height);
});

/// A photo or picture file in grays, upright, for reading; null when it
/// isn't one.
Future<GrayPicture?> pictureOfPhoto(Uint8List photo) async {
  if (await _graysOfPhoto(photo) case final read?) return read;
  final converted = await systemDecoded(photo);
  return converted == null ? null : _graysOfPhoto(converted);
}

Future<GrayPicture?> _graysOfPhoto(Uint8List photo) => Isolate.run(() {
  img.Image? image;
  try {
    image = img.decodeImage(photo);
  } on Object {
    return null; // broken, or not what it looks like
  }
  if (image == null) return null;
  image = img.bakeOrientation(image);
  final longer = math.max(image.width, image.height);
  if (longer > _longest) {
    image = img.copyResize(
      image,
      width: (image.width * _longest / longer).round(),
      height: (image.height * _longest / longer).round(),
      interpolation: img.Interpolation.average,
    );
  }
  final gray = Uint8List(image.width * image.height);
  final channels = image.numChannels;
  var i = 0;
  for (final p in image) {
    // On white where it lets through; one or two channels are gray.
    final solid = switch (channels) {
      2 => p[1] / p.maxChannelValue,
      4 => p.aNormalized,
      _ => 1.0,
    };
    final light = channels < 3 && !image.hasPalette
        ? p.rNormalized
        : 0.299 * p.rNormalized + 0.587 * p.gNormalized + 0.114 * p.bNormalized;
    gray[i++] = (255 * (1 + (light - 1) * solid)).round().clamp(0, 255);
  }
  return (gray: gray, width: image.width, height: image.height);
});

/// The words saved in the PDF itself on [page]; empty for a scan.
Future<List<TextWord>> savedWords(PdfPage page) async {
  final PdfPageRawText? raw;
  try {
    raw = await page.loadText();
  } on Object {
    return const [];
  }
  if (raw == null) return const [];
  final text = raw.fullText;
  final words = <TextWord>[];
  var word = StringBuffer();
  Rect? box;
  void flush() {
    if (box case final b? when word.isNotEmpty) {
      words.add(TextWord(word.toString(), b));
    }
    word = StringBuffer();
    box = null;
  }

  for (var i = 0; i < text.length && i < raw.charRects.length; i++) {
    if (text[i].trim().isEmpty) {
      flush();
      continue;
    }
    word.write(text[i]);
    final r = raw.charRects[i].toRect(page: page);
    if (r.width <= 0 && r.height <= 0) continue;
    final at = Rect.fromLTRB(
      r.left / page.width,
      r.top / page.width,
      r.right / page.width,
      r.bottom / page.width,
    );
    box = box?.expandToInclude(at) ?? at;
  }
  flush();
  return words;
}

final _letters = RegExp(r'\p{L}', unicode: true);

/// Whether [words], saved in the PDF on [page], say what's printed on it: a
/// music font's signs come out as a few odd characters, and a scanning app
/// puts its own name at the foot of the picture.
bool readable(List<TextWord> words, PdfPage page) {
  final said = words.where((w) => _letters.allMatches(w.text).length >= 3);
  final foot = 0.9 * page.height / page.width;
  return said.length >= 2 && said.any((w) => w.box.center.dy < foot);
}
