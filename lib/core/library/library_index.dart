part of 'library.dart';

/// What the library works out from its lists and keeps until they change:
/// read-only views of them, scores by id and by uid, and the categories
/// the menus show. Each list is replaced, never changed in place, so a
/// new one means what was worked out from it is out of date.
class _Indexes {
  // A stable index for random reads. Materialize a new ordered snapshot
  // only when someone asks for a list, preserving existing views.
  final _front = <int>{};
  bool _modified = false;
  Object? version;

  void replace(Score s, {bool front = false}) {
    final old = byId[s.id];
    if (old != null && old.uid != s.uid) byUid.remove(old.uid);
    byId[s.id] = byUid[s.uid] = s;
    if (front) {
      _front.remove(s.id);
      _front.add(s.id);
    }
    _modified = true;
    version = Object();
  }

  List<Score> ordered(List<Score> original) {
    if (!_modified) return original;
    final ordered = [
      for (final id in _front.toList().reversed) byId[id]!,
      for (final s in original)
        if (!_front.contains(s.id)) byId[s.id]!,
    ];
    _front.clear();
    _modified = false;
    _scoresFor = ordered;
    scoresView = UnmodifiableListView(ordered);
    return ordered;
  }

  void reset() {
    _front.clear();
    _modified = false;
    version = null;
  }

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

/// Positive entries live until invalidation. A short negative cache avoids
/// repeating a failed stat for each widget drawing the same missing PDF.
abstract final class _Files {
  static final _present = <String>{};
  static final _missing = <String, int>{};
  static final _clock = Stopwatch()..start();
  static int generation = 0;
  static int _epoch = 0;
  static final _versions = <String, int>{};
  static int version(String? path) => _versions[path] ?? _epoch;

  static void invalidate(String? path) {
    if (path == null || path.startsWith('asset:')) return;
    _present.remove(path);
    _missing.remove(path);
    _versions[path] = ++generation;
  }

  static bool? known(String f) {
    if (_present.contains(f)) return true;
    if ((_missing[f] ?? 0) > _clock.elapsedMilliseconds) return false;
    return null;
  }

  static bool remember(String f, bool there) {
    if (there) {
      _present.add(f);
      _missing.remove(f);
    } else {
      _missing[f] = _clock.elapsedMilliseconds + 500;
    }
    return there;
  }

  static Future<void> warm(Iterable<Score> scores) async {
    if (!AppStorage.persistent) return;
    final start = generation;
    final batch = <Future<void>>[];
    for (final score in scores) {
      if (generation != start) return;
      final path = _fileOf(score);
      if (path == null || path.startsWith('asset:') || known(path) != null) {
        continue;
      }
      // Allow slower total IO to keep file stats off the frame thread.
      batch.add(
        // ignore: avoid_slow_async_io
        AppStorage.file(path).exists().then((found) {
          if (start == generation) remember(path, found);
        }, onError: (Object _) {}),
      );
      if (batch.length == 12) {
        await Future.wait(batch);
        batch.clear();
      }
    }
    await Future.wait(batch);
  }

  static bool exists(String f, [File? file]) {
    return known(f) ?? remember(f, (file ?? AppStorage.file(f)).existsSync());
  }

  static void forget() {
    _present.clear();
    _missing.clear();
    _versions.clear();
    _epoch = ++generation;
  }
}
