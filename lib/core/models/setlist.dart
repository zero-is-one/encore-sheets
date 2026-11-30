import '../sample_data/sample_library.dart';

class Setlist {
  const Setlist({
    required this.id,
    required this.name,
    required this.meta,
    required this.scoreIds,
    this.active = false,
    this.position = 1,
  });

  final String id;
  final String name;
  final String meta;
  final List<int> scoreIds;

  /// The setlist currently being played (shown as LIVE / "Continue setlist").
  final bool active;

  /// 1-based position of the score that is up now (active setlist only).
  final int position;

  List<Score> get scores => [for (final id in scoreIds) scoreById(id)];

  int get minutes => scores.fold(0, (sum, s) => sum + s.minutes);
}
