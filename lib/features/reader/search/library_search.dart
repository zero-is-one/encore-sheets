import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/values/value_match.dart';
import '../../../core/window_mode.dart';
import '../browse/score_filter.dart';
import '../settings/setting_entries.dart';
import '../widgets/reader_tools.dart';
import 'note_search.dart';

/// Where a score's printed text matched, or something written in it (what
/// [note] is): its 0-based [page] (null: a note for the whole score), and
/// the words around the match (the match marked, see `hitStart`).
typedef TextHit = ({int? page, String snippet, NoteKind? note});

/// One thing the search popover lists: a score, setlist, tool or setting,
/// or a score's page whose text or notes matched ([hit]).
typedef SearchItem = ({
  Score? score,
  Setlist? setlist,
  ReaderTool? tool,
  SettingEntry? setting,
  TextHit? hit,
});

SearchItem scoreItem(Score s) =>
    (score: s, setlist: null, tool: null, setting: null, hit: null);
SearchItem pageItem(Score s, TextHit h) =>
    (score: s, setlist: null, tool: null, setting: null, hit: h);
SearchItem setlistItem(Setlist l) =>
    (score: null, setlist: l, tool: null, setting: null, hit: null);
SearchItem toolItem(ReaderTool t) =>
    (score: null, setlist: null, tool: t, setting: null, hit: null);
SearchItem settingItem(SettingEntry e) =>
    (score: null, setlist: null, tool: null, setting: e, hit: null);

/// What the reader's search popover lists for a query: past searches,
/// scores, setlists, tools and settings, each best match first, and the
/// one [best] match of them all. With no query it's every past search, the
/// most recently opened scores, every setlist, and every tool and setting
/// in menu order; [best] is null. The setlists then start with the one
/// being played and those opened lately, newest first: the first
/// [recentSetlists] of them.
typedef LibrarySearch = ({
  List<String> recent,
  List<Score> scores,
  List<Setlist> setlists,
  int recentSetlists,
  List<ReaderTool> tools,
  List<SettingEntry> settings,
  SearchItem? best,
});

/// Scores listed with no query.
const recentScoreCount = 8;

/// How well [text] matches [q] (folded, see [foldValue]: case and accents
/// ignored): 3 starts with it, 2 a word starts with it, 1 holds it, 0
/// doesn't.
int matchRank(String text, String q) => foldedRank(foldValue(text), q);

/// [matchRank] of [t], already folded.
int foldedRank(String t, String q) {
  if (t.startsWith(q)) return 3;
  final at = t.indexOf(q);
  if (at < 0) return 0;
  return _wordBreak.hasMatch(t[at - 1]) ? 2 : 1;
}

final _spaces = RegExp(r'\s+');

final _wordBreak = RegExp(r'[\s\-–—(/,.&]');

/// The tools search offers: those this window has. Locked ones stay:
/// picking one says why it won't open.
List<ReaderTool> get searchableTools => [
  for (final t in ReaderTool.values)
    if (t.available) t,
];

/// The settings search offers: none in a score window, which has no
/// Settings.
List<SettingEntry> get searchableSettings =>
    WindowMode.scoreWindow ? const [] : SettingEntry.values;

LibrarySearch searchLibrary(
  String query, {
  required List<String> recent,
  required AppLocalizations l10n,
  List<String> openedSetlists = const [],
}) {
  final q = foldValue(query);
  final words = q.split(_spaces);
  final library = Library.shared;
  if (q.isEmpty) {
    final all = library.visibleSetlists;
    final byId = {for (final l in all) l.id: l};
    final recentSetlists = <Setlist>{
      ...all.where((l) => l.active),
      for (final id in openedSetlists) ?byId[id],
    };
    return (
      recent: recent,
      // The library keeps scores most recently opened first.
      scores: [...library.visibleScores.take(recentScoreCount)],
      setlists: [
        ...recentSetlists,
        ...all.where((l) => !recentSetlists.contains(l)),
      ],
      recentSetlists: recentSetlists.length,
      tools: searchableTools,
      settings: searchableSettings,
      best: null,
    );
  }

  // Matches of [items], best first (ties keep their order), each with
  // its rank.
  List<(T, int)> ranked<T>(Iterable<T> items, int Function(T) rank) {
    // Only three ranks. Appending in library order keeps ties stable
    // without sorting every match on each keystroke.
    final buckets = [<T>[], <T>[], <T>[]];
    for (final item in items) {
      final r = rank(item);
      if (r > 0) buckets[r - 1].add(item);
    }
    return [
      for (var r = buckets.length; r > 0; r--)
        for (final item in buckets[r - 1]) (item, r),
    ];
  }

  // Scores match on the fields Settings › Search picks, each word in any
  // order, as in the Scores popover; the title ranks them, any other field counts as "holds it".
  final scores = ranked(library.visibleScores, (s) {
    if (!words.every(searchText(s).contains)) return 0;
    return foldedRank(foldedTitle(s), q).clamp(1, 3);
  });
  final setlists = ranked(library.visibleSetlists, (l) {
    final name = matchRank(l.name, q);
    if (name > 0) return name;
    return words.every('${foldValue(l.name)} ${foldValue(l.meta)}'.contains)
        ? 1
        : 0;
  });
  final tools = ranked(searchableTools, (t) => matchRank(t.label(l10n), q));
  // A setting also matches on its category's name ("display").
  final settings = ranked(searchableSettings, (e) {
    final own = matchRank(e.label(l10n), q);
    if (own > 0) return own;
    return matchRank(e.category.title(l10n), q) > 0 ? 1 : 0;
  });

  // The best of each kind's best; on a tie, scores, then setlists, tools,
  // settings.
  SearchItem? best;
  var bestRank = 0;
  void consider(SearchItem item, int rank) {
    if (rank > bestRank) (best, bestRank) = (item, rank);
  }

  if (scores.firstOrNull case (final s, final r)) consider(scoreItem(s), r);
  if (setlists.firstOrNull case (final l, final r)) {
    consider(setlistItem(l), r);
  }
  if (tools.firstOrNull case (final t, final r)) consider(toolItem(t), r);
  if (settings.firstOrNull case (final e, final r)) {
    consider(settingItem(e), r);
  }

  return (
    recent: [
      for (final r in recent)
        if (foldValue(r).contains(q) && foldValue(r) != q) r,
    ],
    scores: [for (final (s, _) in scores) s],
    setlists: [for (final (l, _) in setlists) l],
    recentSetlists: 0,
    tools: [for (final (t, _) in tools) t],
    settings: [for (final (e, _) in settings) e],
    best: best,
  );
}
