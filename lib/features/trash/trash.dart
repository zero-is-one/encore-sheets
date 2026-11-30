import 'package:material_ui/material_ui.dart';

import '../../core/sample_data/sample_library.dart';

/// A score in the Trash, and how many days ago it was deleted.
typedef TrashedScore = ({Score score, int daysAgo});

/// Deleted scores, kept for [keepDays] before they're erased for good.
/// Shared by the whole app, in memory for this run (nothing is saved).
class Trash extends ChangeNotifier {
  static final shared = Trash();

  static const keepDays = 30;

  /// Starts with two sample scores that aren't in the library.
  final List<TrashedScore> items = [
    (
      score: const Score(
        id: 101,
        title: 'Gnossienne No. 1',
        subtitle: 'Lent',
        composer: 'Erik Satie',
        era: 'Impressionist',
        pages: 3,
        tags: ['Recital'],
        cover: CoverStyle.navy,
        lastOpened: 'Last month',
      ),
      daysAgo: 3,
    ),
    (
      score: const Score(
        id: 102,
        title: 'Sonatina in G',
        subtitle: 'Anh. 5 No. 1',
        composer: 'Ludwig van Beethoven',
        era: 'Classical',
        pages: 2,
        tags: ['Grade 3'],
        cover: CoverStyle.paper,
        lastOpened: 'Last month',
      ),
      daysAgo: 12,
    ),
  ];

  bool contains(int id) => items.any((t) => t.score.id == id);

  /// Moves [scores] to the Trash.
  void add(Iterable<Score> scores) {
    items.insertAll(0, [for (final s in scores) (score: s, daysAgo: 0)]);
    notifyListeners();
  }

  void recover(Score s) {
    items.removeWhere((t) => t.score.id == s.id);
    notifyListeners();
  }

  void empty() {
    items.clear();
    notifyListeners();
  }
}
