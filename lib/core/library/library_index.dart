part of 'library.dart';

/// What the library works out from its lists and keeps until they change:
/// read-only views of them, scores by id and by uid, and the categories
/// the menus show. Each list is replaced, never changed in place, so a
/// new one means what was worked out from it is out of date.
class _Indexes {
  List<Score>? _scoresFor;
  List<Score> scoresView = const [];
  Map<int, Score> byId = const {};
  Map<String, Score> byUid = const {};

  List<Setlist>? _setlistsFor;
  List<Setlist> setlistsView = const [];

  /// [LibraryCategories.visibleCategories] and every category by uid, as
  /// last worked out for these libraries and this current one, and the
  /// categories named alike (see [LibraryCategories.categoryValuesOf]).
  List<MusicLibrary>? catsFor;
  String? catsCurrent;
  List<ScoreCategory> visibleCats = const [];
  Map<String, ScoreCategory> catByUid = const {};
  Map<String, List<String>> alike = {};

  void scores(List<Score> scores) {
    if (identical(_scoresFor, scores)) return;
    _scoresFor = scores;
    scoresView = UnmodifiableListView(scores);
    // The first of any repeat wins, as a search from the start would.
    final ids = <int, Score>{};
    final uids = <String, Score>{};
    for (final s in scores) {
      ids.putIfAbsent(s.id, () => s);
      uids.putIfAbsent(s.uid, () => s);
    }
    byId = ids;
    byUid = uids;
  }

  void setlists(List<Setlist> setlists) {
    if (identical(_setlistsFor, setlists)) return;
    _setlistsFor = setlists;
    setlistsView = UnmodifiableListView(setlists);
  }
}

/// The PDFs found in the library folder (by their path in it): covers and
/// the reader ask on every build, and asking the disk each time adds up
/// over a long list. Only finding one is kept, so a file that arrives
/// later is seen at once; one that goes is seen after
/// [Library.invalidateFiles].
abstract final class _Files {
  static final _present = <String>{};
  static int generation = 0;

  static bool exists(String f, [File? file]) {
    if (_present.contains(f)) return true;
    final there = (file ?? AppStorage.file(f)).existsSync();
    if (there) _present.add(f);
    return there;
  }

  static void forget() {
    _present.clear();
    generation++;
  }
}
