import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library.dart';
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
  SetlistPieces(Setlist setlist)
    : entries = [
        for (final e in setlist.availableEntries)
          if (!Library.isMissing(e.score)) e,
      ] {
    for (final s in scores) {
      final open = scoreDocumentRef(s).resolveListenable();
      _docs.add(open);
      open.addListener(_loaded);
      // Opened progressively, only the first page is ready. Measure the
      // rest behind the visible page, for seek previews and the previous
      // piece's last page.
      unawaited(
        open.load().then((_) async {
          if (_disposed) return;
          final before = open.document?.pages.length;
          await Pdfrx.runAsBackgroundWork(
            () async => open.document?.loadPagesProgressively<void>(),
          );
          if (!_disposed && open.document?.pages.length != before) _loaded();
        }),
      );
    }
  }

  /// The pieces in running order (scores no longer in the library, or
  /// whose PDF is missing, left out).
  final List<({int slot, Score score})> entries;
  late final scores = [for (final entry in entries) entry.score];
  final _docs = <PdfDocumentListenable>[];
  bool _disposed = false;
  List<int>? _pageStarts;

  void _loaded() {
    if (_disposed) return;
    _pageStarts = null;
    notifyListeners();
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

  List<int> get _starts => _pageStarts ??= _buildPageStarts();

  List<int> _buildPageStarts() {
    var total = 0;
    return [0, for (var i = 0; i < scores.length; i++) total += pagesIn(i)];
  }

  /// The setlist-wide index of piece [piece]'s first page.
  int startOf(int piece) => _starts[piece.clamp(0, scores.length)];

  /// Pages in the whole setlist.
  int get pageCount => _starts.last;

  /// The piece, and the page in it, of setlist-wide page [page].
  ({int piece, int page}) locate(int page) {
    final starts = _starts;
    var low = 0;
    var high = scores.length - 1;
    if (page >= starts.last) {
      return (piece: high, page: (pagesIn(high) - 1).clamp(0, 1 << 30));
    }
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (page < starts[mid + 1]) {
        high = mid;
      } else {
        low = mid + 1;
      }
    }
    return (piece: low, page: page - starts[low]);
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
