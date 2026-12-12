import 'dart:ui';

import 'package:pdfrx/pdfrx.dart';

/// US Letter (8.5 × 11 in), width over height: the shape every page was
/// drawn at before pages had their own, and the shape assumed for a page
/// that isn't there.
const letterAspect = 8.5 / 11;

/// Page [index]'s (0-based) width over height, as the PDF gives it.
/// Letter if there's no such page. Until pdfrx has measured a page
/// ([measurePages]) this is a guess: the first page's shape.
double pageAspect(PdfDocument document, int index) {
  final pages = document.pages;
  if (index < 0 || index >= pages.length) return letterAspect;
  final p = pages[index];
  if (p.width <= 0 || p.height <= 0) return letterAspect;
  return p.width / p.height;
}

/// [crop] (page fractions) kept on the page and not vanishingly small;
/// the whole page when there's none.
Rect cropBox(Rect? crop) {
  if (crop == null) return const Rect.fromLTRB(0, 0, 1, 1);
  final l = crop.left.clamp(0.0, 0.95);
  final t = crop.top.clamp(0.0, 0.95);
  final r = crop.right.clamp(l + 0.05, 1.0);
  final b = crop.bottom.clamp(t + 0.05, 1.0);
  return Rect.fromLTRB(l, t, r, b);
}

/// Full sheet dimensions needed to fill the displayed crop.
Size wholePageSize(Size shown, Rect? crop) {
  final c = cropBox(crop);
  return Size(shown.width / c.width, shown.height / c.height);
}

/// The shape the page shows at: a page [aspect] (width over height)
/// cropped to [crop] (page fractions) shows as the crop's own shape.
double shownAspect(double aspect, Rect? crop) {
  final c = cropBox(crop);
  return aspect * c.width / c.height;
}

/// Whether every page of [document] has its real size yet.
bool pagesMeasured(PdfDocument document) =>
    document.pages.every((p) => p.isLoaded);

/// Measures every page of [document] (pdfrx opens a PDF knowing only its
/// first page's size, guessing the rest). Safe to call more than once:
/// calls while it runs share one measuring. It runs as background work, so
/// the pages on screen and those drawn ahead are drawn first.
Future<void> measurePages(PdfDocument document) {
  if (pagesMeasured(document)) return Future.value();
  return _measuring[document] ??= Pdfrx.runAsBackgroundWork(
    () => document.loadPagesProgressively<void>(),
  ).whenComplete(() => _measuring[document] = null);
}

final _measuring = Expando<Future<void>>();
