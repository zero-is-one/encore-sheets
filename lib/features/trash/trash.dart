import 'package:material_ui/material_ui.dart';

import '../../core/library/earlier_versions.dart';
import '../../core/sample_data/sample_library.dart';

/// A trashed score and how many days ago it was deleted.
typedef TrashItem = ({Score score, int daysAgo});

/// The library's Trash: deleted scores, and the versions of scores from
/// before their pages were changed, kept for [keepDays] before they're
/// erased for good. A view of [Library.shared] and [EarlierVersions].
class Trash extends ChangeNotifier {
  Trash._();

  static final shared = Trash._();

  static const keepDays = Library.keepDays;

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

  List<TrashItem> get items => [
    for (final t in _library.trash)
      (score: t.score, daysAgo: DateTime.now().difference(t.deletedAt).inDays),
  ];

  /// Scores as they were before a page change, newest first.
  List<EarlierVersion> get versions => EarlierVersions.shared.all;

  /// The deleted scores ([TrashItem]) and [versions] ([EarlierVersion])
  /// together, newest first.
  List<Object> get entries {
    final deleted = items;
    final all = <(DateTime, Object)>[
      for (final (i, t) in _library.trash.indexed) (t.deletedAt, deleted[i]),
      for (final v in versions) (v.changedAt, v),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final e in all) e.$2];
  }

  bool contains(int id) => _library.isTrashed(id);

  /// Moves [scores] to the Trash.
  void add(Iterable<Score> scores) =>
      _library.trashScores([for (final s in scores) s.id]);

  void recover(Score s) => _library.recover(s.id);

  void empty() {
    _library.emptyTrash();
    EarlierVersions.shared.clear();
  }
}
