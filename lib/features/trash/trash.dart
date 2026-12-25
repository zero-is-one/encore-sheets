import 'package:flutter/foundation.dart' show mergeSort;
import 'package:material_ui/material_ui.dart';

import '../../core/library/earlier_versions.dart';
import '../../core/models/relative_time.dart';
import '../../core/sample_data/sample_library.dart';
import '../reader/marks/bookmark_items.dart';

/// A trashed score and how many days ago it was deleted.
typedef TrashItem = ({Score score, int daysAgo, int daysLeft});

/// A trashed setlist and how many days ago it was deleted.
typedef TrashSetlist = ({Setlist setlist, int daysAgo, int daysLeft});

/// The library's Trash: deleted scores and setlists, and the versions of scores from
/// before their pages were changed, kept for [keepDays] before they're
/// erased for good. A view of [Library.shared] and [EarlierVersions].
class Trash extends ChangeNotifier {
  Trash._();

  static final shared = Trash._();

  static const keepDays = Library.keepDays;

  /// Moves on when something outside Tools › Trash (the toast after a
  /// delete) asks to see it: the reader in front opens it.
  static final openAsked = ValueNotifier(0);

  Library get _library => Library.shared;

  @override
  void addListener(VoidCallback listener) {
    _library.addListener(listener);
    EarlierVersions.shared.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    _library.removeListener(listener);
    EarlierVersions.shared.removeListener(listener);
  }

  static int daysSinceDeletion(DateTime at, {DateTime? now}) =>
      calendarDays(at.toLocal(), now ?? DateTime.now()).clamp(0, keepDays);

  // Expiration follows elapsed time, independent of calendar labels.
  static int _daysLeft(DateTime at) =>
      (keepDays - DateTime.now().difference(at).inDays).clamp(0, keepDays);

  List<TrashItem> get items => [
    for (final t in _library.trash)
      (
        score: t.score,
        daysAgo: daysSinceDeletion(t.deletedAt),
        daysLeft: _daysLeft(t.keptSince),
      ),
  ];

  List<TrashSetlist> get setlists => [
    for (final t in _library.trashedSetlists)
      (
        setlist: t.setlist,
        daysAgo: daysSinceDeletion(t.deletedAt),
        daysLeft: _daysLeft(t.keptSince),
      ),
  ];

  /// Scores as they were before a page change, newest first.
  List<EarlierVersion> get versions => EarlierVersions.shared.all;

  /// The deleted scores ([TrashItem]) and setlists ([TrashSetlist]) and
  /// [versions] ([EarlierVersion]) together, newest first.
  List<Object> get entries {
    final deleted = items;
    final lists = setlists;
    // A stable sort: those deleted together keep the library's order.
    final all = <(DateTime, Object)>[
      for (final (i, t) in _library.trash.indexed) (t.deletedAt, deleted[i]),
      for (final (i, t) in _library.trashedSetlists.indexed)
        (t.deletedAt, lists[i]),
      for (final v in versions) (v.changedAt, v),
    ];
    mergeSort(all, compare: (a, b) => b.$1.compareTo(a.$1));
    return [for (final e in all) e.$2];
  }

  bool contains(int id) => _library.isTrashed(id);

  /// Moves [scores] to the Trash.
  void add(Iterable<Score> scores) =>
      _library.trashScores([for (final s in scores) s.id]);

  void recover(Score s) => recoverScore(s.id);

  void recoverSetlist(Setlist l) => _library.recoverSetlist(l.id);

  /// Erases [s] for good, leaving the rest of the Trash.
  void erase(Score s) => _library.eraseFromTrash(s.id);

  /// Erases setlist [l] for good, leaving the rest of the Trash.
  void eraseSetlist(Setlist l) => _library.eraseSetlistFromTrash(l.id);

  void empty() {
    _library.emptyTrash();
    EarlierVersions.shared.clear();
  }
}
