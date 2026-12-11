import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/score_section.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/db/search_db.dart';
import '../../../core/widgets/score_document.dart';

/// Keeps the printed text of every score's pages in the library's search
/// index ([SearchDb.searchPages]), so search finds words inside scores.
/// Works in the background, a score at a time: new scores, and scores
/// whose PDF changed (page edits), are read; scores gone from the library
/// are dropped. Scanned scores have no text, and index as empty.
abstract final class PageTextIndex {
  static Timer? _timer;
  static bool _running = false;

  /// How often it looks for scores to read.
  static const _every = Duration(seconds: 20);

  /// Starts keeping the index (the main app only: a score window reads
  /// what it saves).
  static void start() {
    if (_timer != null || AppStorage.readOnly) return;
    _timer = Timer.periodic(_every, (_) => unawaited(update()));
    unawaited(Future<void>.delayed(const Duration(seconds: 3), update));
  }

  @visibleForTesting
  static void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Reads the scores whose text isn't indexed (or is out of date), and
  /// drops those no longer in the library.
  static Future<void> update({
    Future<List<String>> Function(Score s)? textOf,
  }) async {
    final db = Library.database;
    if (_running || db == null || AppStorage.readOnly) return;
    _running = true;
    try {
      final done = await db.pageTextState();
      final scores = Library.shared.scores;
      final here = {for (final s in scores) s.id};
      for (final id in done.keys) {
        if (!here.contains(id)) await db.dropPageText(id);
      }
      for (final s in scores) {
        // Closed (a restore) or swapped while reading: start over later.
        if (!identical(db, Library.database)) return;
        final version = s.editedAt(ScoreSection.document).toIso8601String();
        if (done[s.id] == version || Library.isMissing(s)) continue;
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
    } on Object catch (e) {
      debugPrint('Could not update the text index: $e');
    } finally {
      _running = false;
    }
  }

  /// [s]'s printed text, a string per page.
  static Future<List<String>> _textOf(Score s) async {
    final doc = await openScoreDocument(s);
    try {
      return [
        for (final page in doc.pages) (await page.loadText())?.fullText ?? '',
      ];
    } finally {
      await doc.dispose();
    }
  }
}
