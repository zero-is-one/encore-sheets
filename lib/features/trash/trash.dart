import 'package:material_ui/material_ui.dart';

import '../../core/sample_data/sample_library.dart';

/// A trashed score and how many days ago it was deleted.
typedef TrashItem = ({Score score, int daysAgo});

/// The library's Trash: deleted scores, kept for [keepDays] before they're
/// erased for good. A view of [Library.shared].
class Trash extends ChangeNotifier {
  Trash._();

  static final shared = Trash._();

  static const keepDays = Library.keepDays;

  Library get _library => Library.shared;

  @override
  void addListener(VoidCallback listener) => _library.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _library.removeListener(listener);

  List<TrashItem> get items => [
    for (final t in _library.trash)
      (score: t.score, daysAgo: DateTime.now().difference(t.deletedAt).inDays),
  ];

  bool contains(int id) => _library.isTrashed(id);

  /// Moves [scores] to the Trash.
  void add(Iterable<Score> scores) =>
      _library.trashScores([for (final s in scores) s.id]);

  void recover(Score s) => _library.recover(s.id);

  void empty() => _library.emptyTrash();
}
