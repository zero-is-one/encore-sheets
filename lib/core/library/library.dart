import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/score.dart';
import '../models/setlist.dart';
import '../sample_data/sample_library.dart' as sample;
import '../storage/app_storage.dart';

/// A score in the Trash and when it was deleted.
typedef TrashedScore = ({Score score, DateTime deletedAt});

/// The library: every score, setlist and trashed score, which setlist is
/// being played and which score is open. Saved to `library.json` whenever
/// it changes (in memory only when storage isn't initialised, as in tests,
/// where it starts with the sample library).
class Library extends ChangeNotifier {
  factory Library.fromJson(Map<String, Object?> j) => Library._(
    scores: [
      for (final s in (j['scores'] as List?) ?? const [])
        Score.fromJson((s as Map).cast()),
    ],
    setlists: [
      for (final l in (j['setlists'] as List?) ?? const [])
        Setlist.fromJson((l as Map).cast()),
    ],
    trash: [
      for (final t in (j['trash'] as List?) ?? const [])
        (
          score: Score.fromJson(((t as Map)['score'] as Map).cast()),
          deletedAt:
              DateTime.tryParse(t['deletedAt'] as String? ?? '') ??
              DateTime.now(),
        ),
    ],
    activeSetlistId: j['active'] as String?,
    activePosition: j['position'] as int? ?? 1,
  );

  Library._({
    required this._scores,
    required this._setlists,
    List<TrashedScore> trash = const [],
    this.activeSetlistId,
    this.activePosition = 1,
  }) : _trash = [...trash];

  /// The sample library (16 scores, 4 setlists), all reading the bundled
  /// test score.
  factory Library.sample() => Library._(
    scores: [...sample.sampleScores],
    setlists: [...sample.sampleSetlists],
    trash: [
      for (final (i, s) in sample.sampleTrash.indexed)
        (
          score: s,
          deletedAt: DateTime.now().subtract(Duration(days: [3, 12][i])),
        ),
    ],
    activeSetlistId: 'spring',
    activePosition: 2,
  );

  static Library shared = Library.sample();

  /// Days a trashed score is kept before it's erased.
  static const keepDays = 30;

  List<Score> _scores;
  List<Setlist> _setlists;
  final List<TrashedScore> _trash;
  String? activeSetlistId;
  int activePosition;

  /// Id of the score open in the reader.
  int? openId;

  /// Scores, most recently opened first.
  List<Score> get scores => List.unmodifiable(_scores);
  List<Setlist> get setlists => List.unmodifiable(_setlists);

  /// Newest first.
  List<TrashedScore> get trash => List.unmodifiable(_trash);

  Setlist? get activeSetlist =>
      _setlists.where((l) => l.id == activeSetlistId).firstOrNull;

  Score? tryById(int id) =>
      _scores.where((s) => s.id == id).firstOrNull ??
      _trash.where((t) => t.score.id == id).firstOrNull?.score;

  Score byId(int id) => tryById(id) ?? (throw StateError('No score $id'));

  Setlist? setlistById(String id) =>
      _setlists.where((l) => l.id == id).firstOrNull;

  /// Every genre and tag in use, for the filter chips.
  List<String> get filterChips {
    final eras = <String>{
      for (final s in _scores)
        if (s.era.isNotEmpty) s.era,
    };
    final tags = <String>{for (final s in _scores) ...s.tags}..removeAll(eras);
    return ['All', ...eras, ...tags];
  }

  int get nextScoreId =>
      [
        0,
        for (final s in _scores) s.id,
        for (final t in _trash) t.score.id,
      ].reduce((a, b) => a > b ? a : b) +
      1;

  // ── Scores ────────────────────────────────────────────────────────────

  /// Replaces the score with [score]'s id.
  void update(Score score) => updateAll([score]);

  void updateAll(Iterable<Score> changed) {
    final byId = {for (final s in changed) s.id: s};
    _scores = [for (final s in _scores) byId[s.id] ?? s];
    _changed();
  }

  void add(Score score) {
    _scores = [score, ..._scores];
    _changed();
  }

  /// Marks [id] open and most recently opened.
  void opened(int id) {
    final s = tryById(id);
    openId = id;
    if (s == null || !_scores.contains(s)) return;
    _scores = [
      s.copyWith(openedAt: DateTime.now()),
      ..._scores.where((x) => x.id != id),
    ];
    _changed();
  }

  void toggleFavorite(int id) {
    final s = byId(id);
    update(s.copyWith(favorite: !s.favorite));
  }

  // ── Trash ─────────────────────────────────────────────────────────────

  bool isTrashed(int id) => _trash.any((t) => t.score.id == id);

  /// Moves [ids] to the Trash.
  void trashScores(Iterable<int> ids) {
    final set = ids.toSet();
    final now = DateTime.now();
    _trash.insertAll(0, [
      for (final s in _scores)
        if (set.contains(s.id)) (score: s, deletedAt: now),
    ]);
    _scores = [
      for (final s in _scores)
        if (!set.contains(s.id)) s,
    ];
    _changed();
  }

  void recover(int id) {
    final t = _trash.where((t) => t.score.id == id).firstOrNull;
    if (t == null) return;
    _trash.remove(t);
    _scores = [..._scores, t.score];
    _changed();
  }

  /// Erases the trashed scores and their files for good.
  void emptyTrash() {
    final gone = [..._trash];
    _trash.clear();
    _setlists = [
      for (final l in _setlists)
        l.copyWith(
          scoreIds: [
            for (final id in l.scoreIds)
              if (!gone.any((t) => t.score.id == id)) id,
          ],
        ),
    ];
    for (final t in gone) {
      _deleteFiles(t.score);
    }
    _changed();
  }

  /// Erases scores trashed more than [keepDays] ago.
  void purgeExpired() {
    final cutoff = DateTime.now().subtract(const Duration(days: keepDays));
    final old = _trash.where((t) => t.deletedAt.isBefore(cutoff)).toList();
    if (old.isEmpty) return;
    _trash.removeWhere(old.contains);
    for (final t in old) {
      _deleteFiles(t.score);
    }
    _changed();
  }

  void _deleteFiles(Score s) {
    if (!AppStorage.persistent) return;
    final f = s.file;
    if (f != null && !f.startsWith('asset:')) {
      final file = AppStorage.file(f);
      if (file.existsSync()) file.deleteSync();
    }
    for (final doc in ['marks/${s.id}', 'ink/${s.id}', 'score/${s.id}']) {
      AppStorage.remove(doc);
    }
  }

  // ── Setlists ──────────────────────────────────────────────────────────

  /// Adds [l], or replaces the setlist with its id. A setlist without an
  /// id ('new') gets one.
  Setlist saveSetlist(Setlist l) {
    final saved = l.id == 'new' || l.id.isEmpty
        ? l.copyWith(id: 'set${DateTime.now().microsecondsSinceEpoch}')
        : l;
    final i = _setlists.indexWhere((x) => x.id == saved.id);
    _setlists = [..._setlists];
    if (i < 0) {
      _setlists.add(saved);
    } else {
      _setlists[i] = saved;
    }
    _changed();
    return saved;
  }

  void deleteSetlist(String id) {
    _setlists = [
      for (final l in _setlists)
        if (l.id != id) l,
    ];
    if (activeSetlistId == id) activeSetlistId = null;
    _changed();
  }

  Setlist duplicateSetlist(Setlist l) =>
      saveSetlist(l.copyWith(id: 'new', name: '${l.name} copy'));

  /// Adds [scoreIds] to the end of setlist [id], skipping ones already in it.
  void addToSetlist(String id, Iterable<int> scoreIds) {
    final l = setlistById(id);
    if (l == null) return;
    saveSetlist(
      l.copyWith(
        scoreIds: [
          ...l.scoreIds,
          for (final s in scoreIds)
            if (!l.scoreIds.contains(s)) s,
        ],
      ),
    );
  }

  void removeFromSetlist(String id, int scoreId) {
    final l = setlistById(id);
    if (l == null) return;
    saveSetlist(
      l.copyWith(
        scoreIds: [
          for (final s in l.scoreIds)
            if (s != scoreId) s,
        ],
      ),
    );
  }

  /// Playing setlist [id], at 1-based [position].
  void play(String id, int position) {
    activeSetlistId = id;
    activePosition = position;
    final l = setlistById(id);
    if (l != null && position == 1) {
      _setlists = [
        for (final x in _setlists)
          x.id == id ? x.copyWith(playedAt: DateTime.now()) : x,
      ];
    }
    _changed();
  }

  // ── Saving ────────────────────────────────────────────────────────────

  void _changed() {
    AppStorage.write('library', toJson());
    notifyListeners();
  }

  /// Rebuilds listeners after an outside change (e.g. ink on a score).
  void touch() => _changed();

  Map<String, Object?> toJson() => {
    'version': 1,
    'scores': [for (final s in _scores) s.toJson()],
    'setlists': [for (final l in _setlists) l.toJson()],
    'trash': [
      for (final t in _trash)
        {'score': t.score.toJson(), 'deletedAt': t.deletedAt.toIso8601String()},
    ],
    'active': activeSetlistId,
    'position': activePosition,
  };

  /// Loads the saved library into [shared], or starts a new one holding
  /// the bundled test score on first run.
  static Future<void> load() async {
    final json = AppStorage.read('library');
    if (json != null) {
      shared = Library.fromJson(json)..purgeExpired();
      return;
    }
    shared = Library._(scores: [await _bundledScore()], setlists: const []);
    shared._changed();
  }

  /// The bundled test score, copied into the library folder.
  static Future<Score> _bundledScore() async {
    const file = 'scores/1.pdf';
    final data = await rootBundle.load(sample.testScoreAsset);
    final f = AppStorage.file(file);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(data.buffer.asUint8List());
    return sample.sampleScores.first.copyWith(
      file: file,
      favorite: false,
      annotated: false,
      openedAt: DateTime.now(),
    );
  }

  /// Absolute path of [s]'s PDF, or null for an asset.
  static String? pathOf(Score s) {
    final f = s.file;
    if (f == null || f.startsWith('asset:') || !AppStorage.persistent) {
      return null;
    }
    final file = AppStorage.file(f);
    return file.existsSync() ? file.path : null;
  }

  static final _revisions = <int, int>{};

  /// Bumped each time score [id]'s PDF is rewritten (page edits), so open
  /// views reload it.
  static int revisionOf(int id) => _revisions[id] ?? 0;
  static void bumpRevision(int id) => _revisions[id] = revisionOf(id) + 1;

  /// Asset name of [s]'s PDF (when it isn't a file).
  static String assetOf(Score s) {
    final f = s.file;
    return f != null && f.startsWith('asset:')
        ? f.substring(6)
        : sample.testScoreAsset;
  }
}
