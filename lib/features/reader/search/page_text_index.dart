import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/score_section.dart';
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

  /// How often it looks for scores to read when all are read.
  static const _every = Duration(seconds: 20);

  /// The pause between turns while there are scores left to read.
  static const _soon = Duration(seconds: 2);

  /// About how long one turn reads for.
  static const _budget = Duration(seconds: 2);

  /// Starts keeping the index (the main app only: a score window reads
  /// what it saves).
  static void start() {
    if (_started || AppStorage.readOnly) return;
    _started = true;
    _next(_first);
  }

  static void _next(Duration after) {
    _timer?.cancel();
    _timer = Timer(after, () async {
      final more = await update(budget: _budget);
      if (_started) _next(more ? _soon : _every);
    });
  }

  @visibleForTesting
  static void stop() {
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
  }) async {
    final db = Library.database;
    if (_running || db == null || AppStorage.readOnly) return false;
    _running = true;
    final clock = Stopwatch()..start();
    try {
      final done = await db.pageTextState();
      final scores = Library.shared.scores;
      final here = {for (final s in scores) s.id};
      for (final id in done.keys) {
        if (!here.contains(id)) await db.dropPageText(id);
      }
      for (final s in scores) {
        // Closed (a restore) or swapped while reading: start over later.
        if (!identical(db, Library.database)) return false;
        final version = s.editedAt(ScoreSection.document).toIso8601String();
        if (done[s.id] == version || Library.isMissing(s)) continue;
        if (budget != null && clock.elapsed > budget) return true;
        List<String> pages;
        try {
          pages = await (textOf ?? _textOf)(s);
        } on Object catch (e) {
          // Unreadable: indexed as empty, so it isn't tried again until
          // its PDF changes.
          debugPrint('Could not read the text of ${s.title}: $e');
          pages = const [];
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
