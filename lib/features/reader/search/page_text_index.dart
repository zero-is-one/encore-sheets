import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/pdf/page_renders.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/db/search_db.dart';
import '../../../core/widgets/score_document.dart';

/// Keeps the printed text of every score's pages in the library's search
/// index ([SearchDb.searchPages]), so search finds words inside scores.
/// Works in the background, a few scores at a time: new scores, and
/// scores whose PDF changed (page edits), are read; scores gone from the
/// library are dropped. Scanned scores have no text, and index as empty.
///
/// It gives way to the reader: PDF work at low priority, a page at a
/// time, waiting while pages are being drawn ([PageRenders.busy]).
abstract final class PageTextIndex {
  static Timer? _timer;
  static bool _running = false;
  static bool _started = false;

  /// How long after launch it starts, so opening the app goes first.
  static const _first = Duration(seconds: 10);

  // Recovery for files arriving outside the app. Normal edits enqueue ids.
  static const _every = Duration(minutes: 30);
  static final _pending = <int>{};

  /// Scores of [_pending] whose pieces show the changed PDF too, and
  /// aren't queued yet ([_queuePieces]).
  static final _books = <int>{};
  static final _performers = <Object>{};
  static bool _reconcile = true;

  static void performing(Object reader, bool active) {
    if (active) {
      _performers.add(reader);
    } else if (_performers.remove(reader) && _performers.isEmpty && _started) {
      _next(_soon);
    }
  }

  static void _changed(int? id) {
    if (id == null) {
      _reconcile = true;
    } else {
      _pending.add(id);
      _books.add(id);
    }
    // Not put off by each change: files can come for hours after a restore.
    final coming = _wait == _soon && (_timer?.isActive ?? false);
    if (!_running && _performers.isEmpty && !coming) _next(_soon);
  }

  /// Queues the pieces inside the scores that changed: in one pass over
  /// the library, as many can change at once (an import).
  static void _queuePieces() {
    if (_books.isEmpty) return;
    final library = Library.shared;
    final uids = {for (final id in _books) ?library.liveScore(id)?.uid};
    _books.clear();
    for (final s in library.scores) {
      if (s.isItem && uids.contains(s.parent)) _pending.add(s.id);
    }
  }

  /// The pause between turns while there are scores left to read.
  static const _soon = Duration(seconds: 2);

  /// About how long one turn reads for.
  static const _budget = Duration(seconds: 2);

  /// Starts keeping the index (the main app only: a score window reads
  /// what it saves).
  static void start() {
    if (_started || AppStorage.readOnly) return;
    _started = true;
    _reconcile = true;
    Library.documentChanged = _changed;
    _next(_first);
  }

  /// What [_timer] was set for.
  static Duration? _wait;

  static void _next(Duration after) {
    _wait = after;
    _timer?.cancel();
    _timer = Timer(after, () async {
      if (_performers.isNotEmpty) return;
      if (after == _every) _reconcile = true;
      final more = await update(budget: _budget, reconcile: false);
      if (_started && _performers.isEmpty) {
        _next(more || _pending.isNotEmpty || _reconcile ? _soon : _every);
      }
    });
  }

  @visibleForTesting
  static void stop() {
    Library.documentChanged = null;
    _pending.clear();
    _books.clear();
    _started = false;
    _timer?.cancel();
    _timer = null;
  }

  /// Reads the scores whose text isn't indexed (or is out of date), and
  /// drops those no longer in the library. With [budget], stops after
  /// about that long. Returns whether scores are left to read.
  static Future<bool> update({
    Future<List<String>> Function(Score s)? textOf,
    Duration? budget,
    bool reconcile = true,
  }) async {
    final db = Library.database;
    if (_running || db == null || AppStorage.readOnly) return false;
    _running = true;
    final clock = Stopwatch()..start();
    try {
      if (reconcile || _reconcile) {
        _reconcile = false;
        final done = await db.pageTextState();
        if (!identical(db, Library.database)) return false;
        final scores = Library.shared.scores;
        for (final s in scores) {
          if (done.remove(s.id) != documentDate(s)) _pending.add(s.id);
        }
        _pending.addAll(done.keys);
      }
      while (_pending.isNotEmpty) {
        _queuePieces();
        if (_performers.isNotEmpty ||
            (budget != null && clock.elapsed > budget)) {
          return true;
        }
        if (!identical(db, Library.database)) return false;
        final id = _pending.first;
        _pending.remove(id);
        final s = Library.shared.liveScore(id);
        if (s == null) {
          await db.dropPageText(id);
          continue;
        }
        await Library.warmFiles([s]);
        if (Library.isMissing(s)) continue;
        final version = documentDate(s);
        List<String> pages;
        try {
          pages = await (textOf ?? _textOf)(s);
        } on _Paused {
          _pending.add(id);
          return true;
        } on Object catch (e) {
          // Perhaps only now (the file was in use): with nothing saved, the
          // next look for scores to read tries it again.
          debugPrint('Could not read the text of ${s.title}: $e');
          if (!identical(db, Library.database)) return false;
          await db.dropPageText(id);
          continue;
        }
        if (!identical(db, Library.database)) return false;
        if (_pending.contains(id) || Library.shared.liveScore(id) == null) {
          continue;
        }
        await db.putPageText(s.id, version, pages);
        // A breath between scores, for the rest of the app.
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      return false;
    } on Object catch (e) {
      debugPrint('Could not update the text index: $e');
      return false;
    } finally {
      _running = false;
    }
  }

  /// [s]'s printed text, a string per page: read at low priority, a page
  /// at a time, after the pages being drawn.
  static Future<List<String>> _textOf(Score s) =>
      Pdfrx.runAsBackgroundWork(() async {
        final doc = await openScoreDocument(s);
        try {
          final out = <String>[];
          for (final page in doc.pages) {
            await _giveWay();
            if (_performers.isNotEmpty) throw const _Paused();
            out.add(await page.loadSearchText(ensureLoaded: true) ?? '');
          }
          return out;
        } finally {
          await doc.dispose();
        }
      });

  /// Waits while the reader is drawing pages (up to a few seconds), and
  /// yields to the rest of the app.
  static Future<void> _giveWay() async {
    for (var i = 0; i < 30 && PageRenders.shared.busy; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await Future<void>.delayed(Duration.zero);
  }
}

class _Paused implements Exception {
  const _Paused();
}
