part of 'library.dart';

/// [Library.fromJson]: the library as saved in `library.json`.
Library _libraryFromJson(Map<String, Object?> j) {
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
          arrivedAt: _parse(t['arrivedAt'] as String?),
        ),
    ],
    setlistTrash: [
      for (final t in (j['setlistTrash'] as List?) ?? const [])
        (
          setlist: Setlist.fromJson(((t as Map)['setlist'] as Map).cast()),
          deletedAt:
              DateTime.tryParse(t['deletedAt'] as String? ?? '') ??
              DateTime.now(),
          arrivedAt: _parse(t['arrivedAt'] as String?),
        ),
    ],
    libraries: [
      for (final l in (j['libraries'] as List?) ?? const [])
        MusicLibrary.fromJson((l as Map).cast()),
    ],
    goneScores: stones(tomb['scores']),
    goneSetlists: stones(tomb['setlists']),
    goneLibraries: stones(tomb['libraries']),
    recoveredSetlists: stones(j['recovered']),
    current: j['current'] as String? ?? '',
    recents: {
      for (final e in ((j['recents'] as Map?) ?? const {}).entries)
        e.key as String: [...(e.value as List).cast<int>()],
    },
    activeSetlistId: j['active'] as String?,
    activePosition: j['position'] as int? ?? 1,
    lastSetlistId: j['last'] as String?,
    lastPosition: j['lastPosition'] as int?,
  );
}

Map<String, String> _stonesJson(Map<String, DateTime> m) => {
  for (final e in m.entries) e.key: e.value.toIso8601String(),
};

/// [Library.toJson]: what `library.json` holds.
Map<String, Object?> _libraryToJson(Library l) => {
  'version': 2,
  'scores': [for (final s in l._scores) s.toJson()],
  'setlists': [for (final x in l._setlists) x.toJson()],
  'trash': [
    for (final t in l._trash)
      {
        'score': t.score.toJson(),
        'deletedAt': t.deletedAt.toIso8601String(),
        'arrivedAt': ?_date(t.arrivedAt),
      },
  ],
  'setlistTrash': [
    for (final t in l._setlistTrash)
      {
        'setlist': t.setlist.toJson(),
        'deletedAt': t.deletedAt.toIso8601String(),
        'arrivedAt': ?_date(t.arrivedAt),
      },
  ],
  'libraries': [for (final x in l._libraries) x.toJson()],
  'tombstones': {
    'scores': _stonesJson(l._goneScores),
    'setlists': _stonesJson(l._goneSetlists),
    'libraries': _stonesJson(l._goneLibraries),
  },
  'recovered': _stonesJson(l.recoveredSetlists),
  'current': l._current,
  'recents': l._recents,
  'active': l.activeSetlistId,
  'position': l.activePosition,
  'last': l.lastSetlistId,
  'lastPosition': l.lastPosition,
};
