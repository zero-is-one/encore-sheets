import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/models/score.dart';
import '../../../core/models/setlist.dart';
import '../../../core/widgets/score_document.dart';

/// A setlist's pieces, held open while a reader shows one of them, so the
/// setlist reads like one long score. The next piece is already open when
/// the reader turns into it, so no loading shows. The seek bar counts
/// [pageCount] pages across all the pieces.
///
/// Each reader holds its own; the next reader opens before the last one
/// closes, so the documents stay open between them.
class SetlistPieces extends ChangeNotifier {
  SetlistPieces(Setlist setlist) : entries = setlist.availableEntries {
    for (final s in scores) {
      final open = scoreDocumentRef(s).resolveListenable();
      _docs.add(open);
      open.addListener(_loaded);
      // Opened progressively, only the first page is ready. Measure the
      // rest behind the visible page, for seek previews and the previous
      // piece's last page.
      unawaited(
        open.load().then(
          (_) => Pdfrx.runAsBackgroundWork(
            () async => open.document?.loadPagesProgressively<void>(),
          ),
        ),
      );
    }
  }

  /// The pieces in running order (scores no longer in the library left
  /// out).
  final List<({int slot, Score score})> entries;
  late final scores = [for (final entry in entries) entry.score];
  final _docs = <PdfDocumentListenable>[];
  bool _disposed = false;

  void _loaded() {
    if (!_disposed) notifyListeners();
  }

  /// Position of [score] in the running order (-1 if it isn't there).
  int indexOf(Score score) => scores.indexWhere((s) => s.id == score.id);

  /// Piece [i]'s document, once it's open.
  PdfDocument? documentAt(int i) =>
      i < 0 || i >= _docs.length ? null : _docs[i].document;

  /// Every piece is open, so the page counts are known.
  bool get ready => _docs.every((d) => d.document != null);

  /// Pages in piece [i] (0 until it's open).
  int pagesIn(int i) => documentAt(i)?.pages.length ?? 0;

  /// The setlist-wide index of piece [piece]'s first page.
  int startOf(int piece) {
    var start = 0;
    for (var i = 0; i < piece && i < scores.length; i++) {
      start += pagesIn(i);
    }
    return start;
  }

  /// Pages in the whole setlist.
  int get pageCount => startOf(scores.length);

  /// The piece, and the page in it, of setlist-wide page [page].
  ({int piece, int page}) locate(int page) {
    var rest = page;
    for (var i = 0; i < scores.length; i++) {
      final n = pagesIn(i);
      if (rest < n) return (piece: i, page: rest);
      rest -= n;
    }
    final last = scores.length - 1;
    return (piece: last, page: (pagesIn(last) - 1).clamp(0, 1 << 30));
  }

  @override
  void dispose() {
    _disposed = true;
    for (final d in _docs) {
      d.removeListener(_loaded);
    }
    super.dispose();
  }
}
