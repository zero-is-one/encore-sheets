import 'package:flutter/foundation.dart' show ValueNotifier;

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/storage/app_storage.dart';
import 'filters/score_filters.dart';

/// Sort order of the Scores popover.
enum ScoreSort {
  title,
  composer,
  played,
  added,
  edited,
  rating,
  difficulty,
  key;

  String label(AppLocalizations l10n) => switch (this) {
    title => l10n.browseSortTitle,
    composer => l10n.browseSortComposer,
    played => l10n.browseSortPlayed,
    added => l10n.browseSortAdded,
    edited => l10n.browseSortEdited,
    rating => l10n.browseSortRating,
    difficulty => l10n.browseSortDifficulty,
    key => l10n.browseSortKey,
  };

  /// The direction picking this sort starts in: A to Z, easiest first and
  /// C to B; dates newest first and ratings most stars first.
  bool get startsAscending => !{played, added, edited, rating}.contains(this);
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

/// How each library's Scores list was last shown, so going back to a library
/// finds it as it was left. The sort is kept on this device; the filters
/// only while the app runs, so it never opens with scores hidden.
class ScoreBrowse {
  ScoreBrowse();

  /// A sort this version doesn't know (saved by a newer one) is Title, A to Z.
  ScoreBrowse._saved(Map<Object?, Object?> j) {
    final known = ScoreSort.values.asNameMap()[j['sort']];
    if (known == null) return;
    sortBy(known);
    if (j['ascending'] case final bool a) ascending = a;
  }

  static const _doc = 'score-browse';

  ScoreFilters filters = ScoreFilters.none;
  ScoreSort sort = ScoreSort.title;

  /// See [sortScores]: false flips [sort].
  bool ascending = true;

  /// Picks [s], starting in its own direction.
  void sortBy(ScoreSort s) {
    sort = s;
    ascending = s.startsAscending;
  }

  /// Moves on when the list should open on what [showJustAdded] was given:
  /// the reader in front opens it.
  static final openAsked = ValueNotifier(0);

  /// Opens the Scores list on [added] alone, whatever it was filtered by.
  static void showJustAdded(Iterable<Score> added) {
    final ids = {for (final s in added) s.id};
    final library = Library.shared;
    // Added to another library than the one showing: All Libraries has them.
    if (!library.visibleScores.any((s) => ids.contains(s.id))) {
      library.switchLibrary('');
    }
    of(library.current).filters = ScoreFilters(justAdded: ids);
    openAsked.value++;
  }

  /// By library uid, for each [Library] (a new or restored one starts
  /// afresh).
  static final _all = Expando<Map<String, ScoreBrowse>>();

  static Map<String, ScoreBrowse> get _views => _all[Library.shared] ??= {
    for (final MapEntry(key: uid, :value)
        in (AppStorage.read(_doc) ?? const {}).entries)
      if (value is Map) uid: ScoreBrowse._saved(value),
  };

  /// Library [uid]'s ('' for All Libraries).
  static ScoreBrowse of(String uid) => _views.putIfAbsent(uid, ScoreBrowse.new);

  /// Saves every library's sort, leaving out libraries deleted since.
  static void save() => AppStorage.write(_doc, {
    for (final MapEntry(key: uid, value: view) in _views.entries)
      if (uid.isEmpty || Library.shared.libraryByUid(uid) != null)
        uid: {'sort': view.sort.name, 'ascending': view.ascending},
  });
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
