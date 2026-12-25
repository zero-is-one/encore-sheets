import 'audio_voice.dart' show PageCue;
import 'saved_loop.dart';
import 'take.dart';

/// A recording taken off a score, with what was set for it there, so Undo
/// can put it all back.
class RemovedTake {
  RemovedTake({
    required this.take,
    required this.key,
    required this.at,
    required this.cues,
    required this.volume,
    required this.start,
    required this.loops,
    required this.order,
    required this.played,
  });

  final Take take;

  /// What the score's audio calls it.
  final String key;

  /// Its place among the takes.
  final int at;
  final List<PageCue> cues;
  final double? volume;
  final Duration? start;

  /// The loops kept that have it.
  final List<SavedLoop> loops;

  /// The order of the score's audio with it, as far as that was fixed.
  final List<String> order;

  /// It was ticked, and what has been ticked in its place, if anything.
  final bool played;
  String? instead;

  /// The [now] order with this back in its place: after what it came after.
  List<String> orderedIn(List<String> now) {
    var i = order.indexOf(key);
    if (i < 0 || now.contains(key)) return now;
    var to = 0;
    while (to == 0 && --i >= 0) {
      to = now.indexOf(order[i]) + 1;
    }
    return [...now]..insert(to, key);
  }
}
