import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/setlist.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/pdf/page_shapes.dart';
import '../../../core/widgets/score_document.dart';

/// A setlist's pieces, held open while a reader shows one of them, so the
/// setlist reads like one long score. The next piece is already open when
/// the reader turns into it, so no loading shows. The seek bar counts
/// [pageCount] pages across all the pieces.
///
/// The piece showing and those nearest it ([focus]) open at once; the rest
/// open one at a time behind them, as background work, so a long setlist
/// doesn't hold up the page on screen. Listeners hear at most once a frame,
/// however many pieces open or are measured in it.
///
/// Each reader holds its own; the next reader opens before the last one
/// closes, so the documents stay open between them.
class SetlistPieces extends ChangeNotifier {
  SetlistPieces(Setlist setlist)
    : entries = [
        for (final e in setlist.availableEntries)
          if (!Library.isMissing(e.score)) e,
      ];

  /// The pieces in running order (scores no longer in the library, or
  /// whose PDF is missing, left out).
  final List<({int slot, Score score})> entries;
  late final scores = [for (final entry in entries) entry.score];
  late final _docs = List<PdfDocumentListenable?>.filled(scores.length, null);
  late final _opening = List<Future<void>?>.filled(scores.length, null);
  bool _disposed = false;
  bool _notifyScheduled = false;
  bool _restRunning = false;
  List<int>? _pageStarts;

  /// Pieces either side of the one showing that open at once.
  static const _near = 2;

  /// The piece [focused] on, or null before the reader names one.
  int? focused;

  /// The reader shows piece [index]: it and the pieces nearest it open at
  /// once, the rest one at a time after them.
  void focus(int index) {
    if (_disposed || focused == index) return;
    focused = index;
    for (var d = 0; d <= _near; d++) {
      _open(index + d);
      _open(index - d);
    }
    unawaited(_openRest());
  }

  void _open(int i, {bool background = false}) {
    if (_disposed || i < 0 || i >= scores.length || _docs[i] != null) return;
    final open = scoreDocumentRef(scores[i]).resolveListenable();
    _docs[i] = open;
    open.addListener(_loaded);
    // Opened progressively, only the first page is ready. Measure the rest
    // behind the visible page, for seek previews and the previous piece's
    // last page.
    Future<void> load() async {
      await open.load();
      final document = open.document;
      if (_disposed || document == null) return;
      await measurePages(document);
      if (_disposed) return;
      // Laid out at its size next time, before it opens ([PageShapes]).
      PageShapes.remember(scores[i], document);
      // Measured: page shapes read from it are real now.
      _loaded();
    }

    _opening[i] = background ? Pdfrx.runAsBackgroundWork(load) : load();
  }

  /// The pieces further away, nearest first, each once the one before it
  /// is open.
  Future<void> _openRest() async {
    if (_restRunning) return;
    _restRunning = true;
    try {
      while (!_disposed) {
        final i = _nearestUnopened();
        if (i == null) break;
        _open(i, background: true);
        try {
          await _opening[i];
        } on Object {
          // A piece that won't open is left out of the seek bar ([failed]).
        }
      }
    } finally {
      _restRunning = false;
    }
  }

  int? _nearestUnopened() {
    final at = focused ?? 0;
    for (var d = 0; d < scores.length; d++) {
      for (final i in [at + d, at - d]) {
        if (i >= 0 && i < scores.length && _docs[i] == null) return i;
      }
    }
    return null;
  }

  /// A piece opened or was measured. Page counts are worked out again at
  /// once; listeners hear once this frame.
  void _loaded() {
    if (_disposed) return;
    _pageStarts = null;
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _notifyScheduled = false;
      if (!_disposed) notifyListeners();
    });
  }

  /// Position of [score] in the running order (-1 if it isn't there).
  int indexOf(Score score) => scores.indexWhere((s) => s.id == score.id);

  /// Piece [i]'s document, once it's open.
  PdfDocument? documentAt(int i) =>
      i < 0 || i >= _docs.length ? null : _docs[i]?.document;

  /// Piece [i]'s PDF tried to open and wouldn't: it has no pages, and
  /// turns pass over it, as they do a missing one.
  bool failed(int i) =>
      i >= 0 &&
      i < _docs.length &&
      _docs[i]?.document == null &&
      _docs[i]?.error != null;

  /// Every piece is open (or won't open, and is left out), so the page
  /// counts are known.
  bool get ready =>
      Iterable<int>.generate(_docs.length)
          .every((i) => documentAt(i) != null || failed(i));

  /// Piece [i]'s page shapes from before ([PageShapes]), while its PDF
  /// isn't open and measured yet; null once it is, or if they aren't known.
  List<double>? shapesAt(int i) {
    if (i < 0 || i >= scores.length || failed(i)) return null;
    final document = documentAt(i);
    if (document != null && pagesMeasured(document)) return null;
    return PageShapes.of(scores[i]);
  }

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
      d?.removeListener(_loaded);
    }
    super.dispose();
  }
}
