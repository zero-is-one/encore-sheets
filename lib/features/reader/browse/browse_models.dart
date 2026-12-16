import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/storage/app_storage.dart';
import 'filters/score_filters.dart';

/// Sort order of the Scores popover.
enum ScoreSort {
  title,
  composer,
  added,
  edited,
  rating,
  difficulty,
  key;

  String label(AppLocalizations l10n) => switch (this) {
    title => l10n.browseSortTitle,
    composer => l10n.browseSortComposer,
    added => l10n.browseSortAdded,
    edited => l10n.browseSortEdited,
    rating => l10n.browseSortRating,
    difficulty => l10n.browseSortDifficulty,
    key => l10n.browseSortKey,
  };

  /// The direction picking this sort starts in: A to Z, easiest first and
  /// C to B; dates newest first and ratings most stars first.
  bool get startsAscending => !{added, edited, rating}.contains(this);
}

/// Sort order of the Setlists popover; [SetlistBrowse.ascending] flips it
/// (but not [mine], the user's own order).
enum SetlistSort {
  name,
  mine,
  played,
  added,
  edited;

  String label(AppLocalizations l10n) => switch (this) {
    name => l10n.browseSortName,
    mine => l10n.browseSortMine,
    played => l10n.browseSortPlayed,
    added => l10n.browseSortAdded,
    edited => l10n.browseSortEdited,
  };

  /// The direction picking this sort starts in: A to Z for names, newest
  /// first for dates.
  bool get startsAscending => inFolders;

  /// Setlists show in their folders; by date, in one list.
  bool get inFolders => this == mine || this == name;
}

/// How each library's Scores list was last shown (its filters and sort),
/// kept while the app runs, so going back to a library finds it as it was
/// left.
class ScoreBrowse {
  ScoreFilters filters = ScoreFilters.none;
  ScoreSort sort = ScoreSort.title;

  /// See [sortScores]: false flips [sort].
  bool ascending = true;

  /// Picks [s], starting in its own direction.
  void sortBy(ScoreSort s) {
    sort = s;
    ascending = s.startsAscending;
  }

  /// By library uid, for each [Library] (a new or restored one starts
  /// afresh).
  static final _all = Expando<Map<String, ScoreBrowse>>();

  /// Library [uid]'s ('' for All Libraries).
  static ScoreBrowse of(String uid) =>
      (_all[Library.shared] ??= {}).putIfAbsent(uid, ScoreBrowse.new);
}

/// How the Setlists list was last sorted and which of its folders are
/// open, kept on this device.
class SetlistBrowse {
  SetlistBrowse();

  SetlistBrowse._saved(Map<String, Object?> j) {
    sort = SetlistSort.values.asNameMap()[j['sort']] ?? SetlistSort.name;
    ascending = j['ascending'] as bool? ?? sort.startsAscending;
    open.addAll([...?(j['open'] as List?)?.whereType<String>()]);
  }

  static const _doc = 'setlist-browse';

  SetlistSort sort = SetlistSort.name;

  /// A to Z, oldest first; false: Z to A, newest first.
  bool ascending = true;

  /// Picks [s], starting in its own direction.
  void sortBy(SetlistSort s) {
    sort = s;
    ascending = s.startsAscending;
  }

  /// Paths of the open folders.
  final open = <String>{};

  /// The setlist whose folders were last opened to show it.
  String? shown;

  void toggle(String folder) {
    if (!open.remove(folder)) open.add(folder);
    save();
  }

  /// Opens [folder] and those it's in.
  void reveal(String folder) {
    final before = open.length;
    for (var f = folder; f.isNotEmpty; f = folderParent(f)) {
      open.add(f);
    }
    if (open.length != before) save();
  }

  /// Folder [from] is now [to]: open ones stay open.
  void moved(String from, String to) {
    final now = {for (final f in open) folderMoved(f, from, to)};
    open
      ..clear()
      ..addAll(now);
    save();
  }

  void save() => AppStorage.write(_doc, {
    'sort': sort.name,
    'ascending': ascending,
    'open': [...open],
  });

  static final _all = Expando<SetlistBrowse>();

  /// The current [Library]'s (a new or restored one starts afresh).
  static SetlistBrowse get shared =>
      _all[Library.shared] ??= switch (AppStorage.read(_doc)) {
        final j? => SetlistBrowse._saved(j),
        null => SetlistBrowse(),
      };
}
