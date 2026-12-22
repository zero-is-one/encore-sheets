import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'page_analysis.dart';

/// The lines of music (systems) on each page of the open score, for Line
/// by line turns (Settings' Scroll step). A page is looked at the first
/// time it's asked about, in the background, and kept; until then, and
/// for a page with no lines found (a blank page, a photo), [of] gives
/// null and the turn takes an ordinary step.
///
/// Kept apart from Reflow's zones (`ScoreMarks.zones`), which are saved
/// with the score and can be an even guess.
class PageLines {
  PdfDocument? _document;
  final Map<int, List<Rect>> _found = {};
  final Set<int> _looking = {};

  /// [page]'s lines (page fractions, top to bottom), or null while
  /// they're being looked for or none were found.
  List<Rect>? of(PdfDocument document, int page) {
    if (!identical(document, _document)) {
      _document = document;
      _found.clear();
      _looking.clear();
    }
    if (_found[page] case final lines?) return lines.isEmpty ? null : lines;
    if (page >= 0 && page < document.pages.length && _looking.add(page)) {
      unawaited(_find(document, page));
    }
    return null;
  }

  Future<void> _find(PdfDocument document, int page) async {
    List<Rect> lines;
    try {
      lines = await detectSystems(document.pages[page]) ?? const [];
    } on Object {
      lines = const [];
    }
    if (identical(document, _document)) _found[page] = lines;
  }
}
