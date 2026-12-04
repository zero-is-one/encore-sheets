import 'dart:ui';

import 'package:pdfrx/pdfrx.dart';

import '../../../core/pdf/page_shape.dart';
import '../annotation/ink/ink_model.dart';
import '../annotation/ink/ink_page_space.dart';
import 'score_marks.dart';

/// Every page was once drawn in a Letter-shaped box, and ink and marks were
/// saved as fractions of that box. Now each page has its own shape, so
/// positions are fractions of the page. This converts a score's saved ink
/// and marks once, when it opens, keeping everything where it showed:
/// a Letter page is unchanged; on an A4 page marks move out a little from
/// the middle; on a landscape page, up and down. Ink drawn on the blank
/// paper beside a page lands off it, and is kept but not shown.
///
/// Waits for pdfrx to measure every page first. Hands [ink] the pages'
/// shapes, for layer files saved the old way.
Future<void> toPageSpace(
  PdfDocument document,
  ScoreInk ink,
  ScoreMarks marks,
) => _running[ink.id] ??= _toPageSpace(
  document,
  ink,
  marks,
).whenComplete(() => _running.remove(ink.id));

/// Conversions under way, by score.
final _running = <int, Future<void>>{};

Future<void> _toPageSpace(
  PdfDocument document,
  ScoreInk ink,
  ScoreMarks marks,
) async {
  if (!pagesMeasured(document)) await measurePages(document);
  final aspects = [
    for (var i = 0; i < document.pages.length; i++) pageAspect(document, i),
  ];
  double aspectOf(int page) =>
      page >= 0 && page < aspects.length ? aspects[page] : letterAspect;
  ink.aspectOf = aspectOf;
  if (ink.sheetSpace) ink.replaceAll(inkToPageSpace(ink.pages, aspectOf));
  if (marks.sheetSpace) {
    marksToPageSpace(marks, aspectOf);
    marks.sheetSpace = false;
    marks.changed();
  }
}

/// Converts [m]'s positions from fractions of the Letter-shaped box to
/// fractions of each page ([aspectOf], 0-based). Kept zooms are dropped:
/// they were for the old box, and the page starts at its fit again.
void marksToPageSpace(ScoreMarks m, double Function(int page) aspectOf) {
  SheetToPage on(int page) => SheetToPage(aspectOf(page));
  for (final l in m.links) {
    l.at = on(l.from).point(l.at);
    l.landing = on(l.to).point(l.landing);
  }
  for (final b in m.buttons) {
    b.at = on(b.page).point(b.at);
  }
  for (final (n, p) in [...m.pastes].indexed) {
    m.pastes[n] = PastedMusic(
      from: p.from,
      rect: on(p.from).rect(p.rect),
      page: p.page,
      at: on(p.page).point(p.at),
    );
  }
  for (final (n, c) in [...m.cuts].indexed) {
    m.cuts[n] = (page: c.page, rect: on(c.page).rect(c.rect));
  }
  for (final e in m.zones.entries) {
    final to = on(e.key);
    m.zones[e.key] = [for (final r in e.value) _onPage(to.rect(r))];
  }
  for (final e in m.crops.entries) {
    m.crops[e.key] = _onPage(on(e.key).rect(e.value));
  }
  for (final e in m.splits.entries) {
    m.splits[e.key] = on(e.key).y(e.value).clamp(0.05, 0.95);
  }
  m.zooms.clear();
  m.landscapeZooms.clear();
}

/// [r] kept on the page: a crop or zone reaching onto the old box's blank
/// paper stops at the page's edge.
Rect _onPage(Rect r) => Rect.fromLTRB(
  r.left.clamp(0.0, 1.0),
  r.top.clamp(0.0, 1.0),
  r.right.clamp(0.0, 1.0),
  r.bottom.clamp(0.0, 1.0),
);
