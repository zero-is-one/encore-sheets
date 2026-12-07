import '../../../../core/models/setlist.dart';
import 'created_filter.dart';
import 'score_filters.dart';

/// When a setlist was last played, for the Last played filter.
enum SetlistPlayed { thisWeek, thisMonth, never }

/// The Setlists popover's filters: values within a group widen the match,
/// groups narrow it. Empty groups don't filter.
class SetlistFilters {
  const SetlistFilters({
    this.folders = const {},
    this.played = const {},
    this.length,
    this.emptySlots = false,
    this.perform = false,
    this.created,
  });

  static const none = SetlistFilters();

  final Set<String> folders;
  final Set<SetlistPlayed> played;

  /// The setlist's total length.
  final LengthFilter? length;

  /// Only setlists with a slot still waiting for a score.
  final bool emptySlots;

  /// Only setlists that open in performance mode.
  final bool perform;

  /// When the setlist was made.
  final CreatedFilter? created;

  bool get isEmpty =>
      folders.isEmpty &&
      played.isEmpty &&
      length == null &&
      !emptySlots &&
      !perform &&
      created == null;

  bool matches(Setlist l, {required DateTime now}) {
    if (folders.isNotEmpty && !folders.contains(l.folder)) return false;
    if (played.isNotEmpty && !played.any((p) => _played(p, l, now))) {
      return false;
    }
    if (length case final band? when !band.contains(l.minutes)) return false;
    if (emptySlots && l.placeholders.isEmpty) return false;
    if (perform && !l.perform) return false;
    if (created case final c? when !c.matches(l.addedAt, now: now)) {
      return false;
    }
    return true;
  }

  static bool _played(SetlistPlayed p, Setlist l, DateTime now) {
    final at = l.playedAt;
    return switch (p) {
      SetlistPlayed.never => at == null,
      SetlistPlayed.thisWeek =>
        at != null && now.difference(at) <= const Duration(days: 7),
      SetlistPlayed.thisMonth =>
        at != null && now.difference(at) <= const Duration(days: 30),
    };
  }

  SetlistFilters copyWith({
    Set<String>? folders,
    Set<SetlistPlayed>? played,
    LengthFilter? length,
    bool clearLength = false,
    bool? emptySlots,
    bool? perform,
    CreatedFilter? created,
    bool clearCreated = false,
  }) => SetlistFilters(
    folders: folders ?? this.folders,
    played: played ?? this.played,
    length: clearLength ? null : length ?? this.length,
    emptySlots: emptySlots ?? this.emptySlots,
    perform: perform ?? this.perform,
    created: clearCreated ? null : created ?? this.created,
  );
}
