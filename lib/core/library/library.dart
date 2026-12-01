import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/item_uid.dart';
import '../models/score.dart';
import '../models/setlist.dart';
import '../sample_data/sample_library.dart' as sample;
import '../storage/app_storage.dart';

part 'library_items.dart';
part 'library_setlists.dart';
part 'library_starter.dart';
part 'library_sync.dart';
part 'library_trash.dart';

/// A score in the Trash and when it was deleted.
typedef TrashedScore = ({Score score, DateTime deletedAt});

/// The library: every score, setlist and trashed score, which setlist is
/// being played and which score is open. Saved to `library.json` whenever
/// it changes (in memory only when storage isn't initialised, as in tests,
/// where it starts with the sample library).
///
/// Every score and setlist has a permanent `uid` shared across synced
/// devices, and an `updatedAt` the library bumps on each edit. Erased
/// scores and deleted setlists leave a tombstone (uid → when), so sync
/// can tell a deletion from an item the other device never had.
class Library extends ChangeNotifier {
  factory Library.fromJson(Map<String, Object?> j) {
    Map<String, DateTime> stones(Object? m) => {
      for (final e in ((m as Map?) ?? const {}).entries)
        e.key as String: ?DateTime.tryParse(e.value as String? ?? ''),
    };
    final tomb = (j['tombstones'] as Map?) ?? const {};
    return Library._(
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
      goneScores: stones(tomb['scores']),
      goneSetlists: stones(tomb['setlists']),
      activeSetlistId: j['active'] as String?,
      activePosition: j['position'] as int? ?? 1,
    );
  }

  /// Items saved before uids existed get one here (see [legacyScoreUid]).
  Library._({
    required List<Score> scores,
    required List<Setlist> setlists,
    List<TrashedScore> trash = const [],
    Map<String, DateTime> goneScores = const {},
    Map<String, DateTime> goneSetlists = const {},
    this.activeSetlistId,
    this.activePosition = 1,
  }) : _scores = [for (final s in scores) _withUid(s)],
       _setlists = [
         for (final l in setlists)
           l.uid.isEmpty ? l.copyWith(uid: legacySetlistUid(l)) : l,
       ],
       _trash = [
         for (final t in trash)
           (score: _withUid(t.score), deletedAt: t.deletedAt),
       ],
       _goneScores = {...goneScores},
       _goneSetlists = {...goneSetlists};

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

  /// Days a tombstone is kept: long enough for every device to sync.
  static const keepTombstoneDays = 365;

  static Score _withUid(Score s) =>
      s.uid.isEmpty ? s.copyWith(uid: legacyScoreUid(s)) : s;

  List<Score> _scores;
  List<Setlist> _setlists;
  final List<TrashedScore> _trash;
  final Map<String, DateTime> _goneScores;
  final Map<String, DateTime> _goneSetlists;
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

  /// [s] as just edited: a uid if it has none, and updatedAt now.
  static Score _edited(Score s) => s.copyWith(
    uid: s.uid.isEmpty ? newUid() : null,
    updatedAt: DateTime.now(),
  );

  /// Replaces the score with [score]'s id.
  void update(Score score) => updateAll([score]);

  void updateAll(Iterable<Score> changed) {
    final byId = {for (final s in changed) s.id: s};
    _scores = [
      for (final s in _scores)
        if (byId[s.id] case final c?)
          _edited(c.uid.isEmpty ? c.copyWith(uid: s.uid) : c)
        else
          s,
    ];
    _changed();
  }

  void add(Score score) {
    _scores = [_edited(score), ..._scores];
    _goneScores.remove(_scores.first.uid);
    _changed();
  }

  /// Marks [id] open and most recently opened. (Not an edit: opening
  /// doesn't change what syncs.)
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

  // ── Saving ────────────────────────────────────────────────────────────

  void _changed() {
    AppStorage.write('library', toJson());
    notifyListeners();
  }

  /// Rebuilds listeners after an outside change (e.g. ink on a score).
  void touch() => _changed();

  Map<String, Object?> toJson() => {
    'version': 2,
    'scores': [for (final s in _scores) s.toJson()],
    'setlists': [for (final l in _setlists) l.toJson()],
    'trash': [
      for (final t in _trash)
        {'score': t.score.toJson(), 'deletedAt': t.deletedAt.toIso8601String()},
    ],
    'tombstones': {
      'scores': {
        for (final e in _goneScores.entries) e.key: e.value.toIso8601String(),
      },
      'setlists': {
        for (final e in _goneSetlists.entries) e.key: e.value.toIso8601String(),
      },
    },
    'active': activeSetlistId,
    'position': activePosition,
  };

  /// Loads the saved library into [shared], or starts a new one holding
  /// the bundled test score, the starter pieces and a starter setlist on
  /// first run. A saved library never gets the starter set added.
  static Future<void> load() async {
    final json = AppStorage.read('library');
    if (json != null) {
      shared = Library.fromJson(json)..purgeExpired();
      // Saves any uids just given to items saved before uids existed.
      if (json['version'] != 2) shared._changed();
      return;
    }
    shared = Library._(
      scores: [await _bundledScore(), ...await _starterScores()],
      setlists: const [starterSetlist],
    );
    shared._changed();
  }

  /// The bundled test score, copied into the library folder.
  static Future<Score> _bundledScore() async {
    final file = await _copyAsset(sample.testScoreAsset, 1);
    return sample.sampleScores.first.copyWith(
      file: file,
      favorite: false,
      annotated: false,
      openedAt: DateTime.now(),
      uid: bundledScoreUid,
    );
  }

  /// Absolute path of [s]'s PDF (its parent's for an item), or null for an
  /// asset.
  static String? pathOf(Score s) {
    final f = _fileOf(s);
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
    final f = _fileOf(s);
    return f != null && f.startsWith('asset:')
        ? f.substring(6)
        : sample.testScoreAsset;
  }
}
