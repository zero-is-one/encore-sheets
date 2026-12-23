import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/score.dart';
import '../annotation/ink/ink_model.dart';
import '../annotation/layers/score_layers.dart';
import '../annotation/stamps/stamps.dart';
import '../marks/score_marks.dart';

/// Where a match was found.
enum FindSource {
  text,
  annotation,
  bookmark;

  String label(AppLocalizations l10n) => switch (this) {
    text => l10n.findSourceText,
    annotation => l10n.findSourceAnnotation,
    bookmark => l10n.findSourceBookmark,
  };
}

/// One match: its 0-based [page], [source], the words around it, and
/// roughly where it sits on the page (fractions), for the outline.
typedef FindHit = ({
  int? piece,
  int page,
  FindSource source,
  String snippet,
  Rect at,
});

/// A run of words printed on a page, and where it sits (page fractions).
typedef PageWords = ({int page, String text, Rect at});

/// The printed text of a score, line by line, read from its PDF once.
/// Scanned scores have none (only their annotations and bookmarks are
/// searched then).
class ScoreTextIndex {
  ScoreTextIndex([List<PageWords>? lines]) : lines = lines ?? [];

  final List<PageWords> lines;

  /// Reads every page's text from [doc].
  static Future<ScoreTextIndex> read(
    PdfDocument doc, {
    bool Function()? cancelled,
  }) async {
    final lines = <PageWords>[];
    for (final (p, page) in doc.pages.indexed) {
      if (cancelled?.call() ?? false) break;
      final PdfPageRawText? raw;
      try {
        raw = await page.loadText();
      } on Object {
        continue;
      }
      if (raw == null) continue;
      _splitLines(p, page, raw, lines);
    }
    return ScoreTextIndex(lines);
  }

  /// Breaks [raw] into lines (at line breaks), each with the box around
  /// its characters.
  static void _splitLines(
    int p,
    PdfPage page,
    PdfPageRawText raw,
    List<PageWords> out,
  ) {
    final text = raw.fullText;
    var start = 0;
    void flush(int end) {
      final t = text.substring(start, end).trim();
      if (t.isNotEmpty) {
        Rect? box;
        for (var i = start; i < end && i < raw.charRects.length; i++) {
          // As shown: the text of a turned page is where it was before.
          final r = raw.charRects[i].toRect(page: page);
          final f = Rect.fromLTRB(
            r.left / page.width,
            r.top / page.height,
            r.right / page.width,
            r.bottom / page.height,
          );
          if (f.width <= 0 && f.height <= 0) continue;
          box = box == null ? f : box.expandToInclude(f);
        }
        out.add((
          page: p,
          text: t,
          at: box ?? const Rect.fromLTWH(0, 0, 1, 0.05),
        ));
      }
      start = end + 1;
    }

    for (var i = 0; i < text.length; i++) {
      if (text[i] == '\n' || text[i] == '\r') flush(i);
    }
    if (start < text.length) flush(text.length);
  }
}

/// The words [i] shows on the page; null for a stroke, or a stamp that
/// draws a sign or a picture (its text is only what names it).
String? _words(InkItem i) {
  final text = i.text;
  if (i.kind == InkKind.text) return text;
  if (i.isStroke) return null;
  if (StyledText.parse(text) case final t?) return t.text;
  if (framedStamp(text) case final f?) return f.text;
  const named = [smuflPrefix, iconPrefix, minePrefix, imagePrefix];
  return named.any(text.startsWith) ? null : text;
}

/// How many pages [score] has, for a piece of a book: it keeps marks for
/// pages it no longer shows. Null for any other score, which has none.
int? pagesOfPiece(Score score) => score.isItem ? score.pages : null;

/// Matches for [query] in the score's printed text ([text]), its typed
/// annotations ([ink]) and its bookmarks ([marks]), in page order. Case
/// doesn't matter. Only those on its first [pages] pages, when given.
List<FindHit> findInScore(
  String query,
  ScoreMarks marks, {
  ScoreTextIndex? text,
  ScoreInk? ink,
  int? pages,
  int? piece,
  String? title,
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  String label(String s) => title == null ? s : '$title  -  $s';
  // Ink on a deleted layer shows nowhere.
  final layers = {
    if (ink != null)
      for (final l in ink.layers) l.id,
  };
  final hits = <FindHit>[
    for (final w in text?.lines ?? const <PageWords>[])
      if (w.text.toLowerCase().contains(q))
        (
          piece: piece,
          page: w.page,
          source: FindSource.text,
          snippet: label(w.text),
          at: w.at,
        ),
    if (ink != null)
      for (final e in ink.pages.entries)
        for (final i in e.value)
          if (_words(i) case final words?
              when words.toLowerCase().contains(q) && layers.contains(i.layer))
            (
              piece: piece,
              page: e.key,
              source: FindSource.annotation,
              snippet: label(words),
              at: i.boundsOn(ink.aspectOn(e.key)),
            ),
    for (final b in marks.bookmarks)
      if (b.title.toLowerCase().contains(q))
        (
          piece: piece,
          page: b.start,
          source: FindSource.bookmark,
          snippet: label(b.title),
          at: const Rect.fromLTWH(0.04, 0.02, 0.92, 0.06),
        ),
  ]..sort((a, b) => a.page.compareTo(b.page));
  if (pages != null) hits.removeWhere((h) => h.page >= pages);
  return hits;
}
