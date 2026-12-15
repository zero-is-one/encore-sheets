import '../../../../core/models/setlist.dart';
import '../../../../core/models/setlist_folders.dart';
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
    this.pages,
    this.emptySlots = false,
    this.perform = false,
    this.created,
  });

  static const none = SetlistFilters();

  /// Folder paths; each also matches the folders inside it. '' is no
  /// folder.
  final Set<String> folders;
  final Set<SetlistPlayed> played;

  /// The total page count of the setlist's scores.
  final PagesFilter? pages;

  /// Only setlists with a slot still waiting for a score.
  final bool emptySlots;

  /// Only setlists that open in performance mode.
  final bool perform;

  /// When the setlist was made.
  final CreatedFilter? created;

  bool get isEmpty =>
      folders.isEmpty &&
      played.isEmpty &&
      pages == null &&
      !emptySlots &&
      !perform &&
      created == null;

  bool matches(Setlist l, {required DateTime now}) {
    if (folders.isNotEmpty && !foldersOf(l).any(folders.contains)) {
      return false;
    }
    if (played.isNotEmpty && !played.any((p) => _played(p, l, now))) {
      return false;
    }
    if (pages case final band? when !band.contains(l.pages)) return false;
    if (emptySlots && l.placeholders.isEmpty) return false;
    if (perform && !l.perform) return false;
    if (created case final c? when !c.matches(l.addedAt, now: now)) {
      return false;
    }
    return true;
  }

  /// The folder [l] is in and those around it; '' for none.
  static List<String> foldersOf(Setlist l) {
    final path = cleanFolder(l.folder);
    if (path.isEmpty) return const [''];
    return [for (var f = path; f.isNotEmpty; f = folderParent(f)) f];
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
    PagesFilter? pages,
    bool clearPages = false,
    bool? emptySlots,
    bool? perform,
    CreatedFilter? created,
    bool clearCreated = false,
  }) => SetlistFilters(
    folders: folders ?? this.folders,
    played: played ?? this.played,
    pages: clearPages ? null : pages ?? this.pages,
    emptySlots: emptySlots ?? this.emptySlots,
    perform: perform ?? this.perform,
    created: clearCreated ? null : created ?? this.created,
  );
}
