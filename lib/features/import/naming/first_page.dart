import 'dart:isolate';
import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

import '../../../core/text_reader/page_words.dart';
import '../../../core/text_reader/text_reader.dart';
import '../../../core/text_reader/text_word.dart';
import '../../reader/marks/systems/page_ink.dart';
import '../../reader/marks/systems/staff_finder.dart';
import '../job/import_units.dart';
import 'title_finder.dart';

/// The title and composer printed on the first page of [unit], when its
/// file's name says nothing ("scan_0042.pdf"); none for any other. Never
/// throws: a file that can't be read has none either.
Future<PrintedNames> readUnitNames(ImportUnit unit) async {
  if (!namesNeedReading(unit)) return noNames;
  try {
    final bytes = await unit.files.first.readAsBytes();
    return unit.kind == ImportKind.pdf
        ? await readPdfNames(bytes)
        : await readPhotoNames(bytes);
  } on Object {
    return noNames;
  }
}

/// Whether [unit] is pages with an empty name.
bool namesNeedReading(ImportUnit unit) =>
    (unit.kind == ImportKind.pdf || unit.kind == ImportKind.image) &&
    isEmptyName(stemOf(unit.fileName));

/// The names printed on [pdf]'s first page.
Future<PrintedNames> readPdfNames(Uint8List pdf) async {
  final doc = await PdfDocument.openData(pdf);
  try {
    if (doc.pages.isEmpty) return noNames;
    final page = doc.pages.first;
    final picture = await pictureOfPage(page);
    if (picture == null) return noNames;
    return await _names(picture, await _ofPage(page, picture));
  } finally {
    await doc.dispose();
  }
}

/// The names printed on a page in [photo].
Future<PrintedNames> readPhotoNames(Uint8List photo) async {
  final picture = await pictureOfPhoto(photo);
  if (picture == null) return noNames;
  return _names(picture, await TextReader.shared.read(picture));
}

Future<List<TextWord>?> _ofPage(PdfPage page, GrayPicture picture) async {
  final saved = await savedWords(page);
  return readable(saved, page) ? saved : TextReader.shared.read(picture);
}

Future<PrintedNames> _names(GrayPicture picture, List<TextWord>? words) async {
  if (words == null || words.isEmpty) return noNames;
  final music = await _musicOn(picture);
  return findNames(
    words,
    height: picture.height / picture.width,
    musicTop: music?.top,
    staffSpace: music?.space ?? 0,
  );
}

/// Where the first staff starts and the space between its lines, in page
/// widths; null without staves.
Future<({double top, double space})?> _musicOn(GrayPicture picture) {
  final (:gray, :width, :height) = picture;
  return Isolate.run(() {
    // Half as fine: enough for staff lines, and four times as fast.
    final half = width >= 1400;
    final page = half ? _halved(gray, width, height) : null;
    final staves = findStaves(
      PageInk.of(page ?? PageGrey(width, height, gray)),
    );
    if (staves.isEmpty) return null;
    final first = staves.reduce((a, b) => a.top < b.top ? a : b);
    final across = half ? width ~/ 2 : width;
    return (top: first.top / across, space: first.space / across);
  });
}

PageGrey _halved(Uint8List gray, int width, int height) {
  final w = width ~/ 2, h = height ~/ 2;
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    final a = y * 2 * width, b = a + width;
    for (var x = 0; x < w; x++) {
      final i = x * 2;
      out[y * w + x] =
          (gray[a + i] + gray[a + i + 1] + gray[b + i] + gray[b + i + 1]) >> 2;
    }
  }
  return PageGrey(w, h, out);
}
