import '../../../core/models/score_section.dart';
import 'canonical.dart' show contentKey;
import 'item_record.dart';

/// A file a score uses (its PDF, its linked audio), known by content.
class FileRef {
  const FileRef({required this.hash, required this.size, this.ext = 'pdf'});

  factory FileRef.fromJson(Map<String, Object?> j) => FileRef(
    hash: j['h'] as String? ?? '',
    size: j['s'] as int? ?? 0,
    ext: j['e'] as String? ?? 'pdf',
  );

  /// SHA-1 of the bytes (hex).
  final String hash;
  final int size;

  /// File name extension, without the dot ("pdf", "m4a").
  final String ext;

  Map<String, Object?> toJson() => {'h': hash, 's': size, 'e': ext};

  /// The file inside a section's [data] under [key], if any.
  static FileRef? inData(Object? data, String key) {
    if (data is! Map) return null;
    final f = data[key];
    return f is Map ? FileRef.fromJson(f.cast()) : null;
  }
}

/// One part of a score as one side has it: its content ([data]), a
/// fingerprint of that content ([key]) and when it last changed ([at]).
class SectionValue {
  SectionValue({required this.at, required this.data, String? key, this.by})
    : key = key ?? contentKey(data);

  factory SectionValue.fromJson(Map<String, Object?> j) => SectionValue(
    at:
        DateTime.tryParse(j['at'] as String? ?? '')?.toUtc() ??
        DateTime.utc(1970),
    data: j['d'],
    key: j['k'] as String?,
    by: j['by'] as String?,
  );

  final DateTime at;
  final Object? data;
  final String key;

  /// The device that put it in a cloud folder, to name the version by (only
  /// for annotations; null when it isn't known).
  final String? by;

  /// No content: the part is empty on this side (no ink, no MIDI…).
  bool get isEmpty => data == null;

  Map<String, Object?> toJson() => {
    'at': at.toUtc().toIso8601String(),
    'k': key,
    'd': data,
    'by': ?by,
  };
}

/// One score as one side has it: its permanent [uid], its title (for
/// logs, dialogs and setlist slots) and each of its parts.
class SideScore {
  SideScore({
    required this.uid,
    required this.title,
    required this.sections,
    this.parent = '',
    this.records,
  });

  factory SideScore.fromJson(String uid, Map<String, Object?> j) => SideScore(
    uid: uid,
    title: j['title'] as String? ?? '',
    parent: j['parent'] as String? ?? '',
    records: recordsFromJson(j['recs']),
    sections: {
      for (final e in ((j['parts'] as Map?) ?? const {}).entries)
        ?ScoreSection.values.asNameMap()[e.key]: SectionValue.fromJson(
          (e.value as Map).cast(),
        ),
    },
  );

  final String uid;
  final String title;

  /// Uid of the score whose PDF it shows, for an item ('' otherwise).
  final String parent;
  final Map<ScoreSection, SectionValue> sections;

  /// When each small part of it changed; null when that side keeps none
  /// (an older version of the app, or not worked out yet).
  final Records? records;

  bool get isItem => parent.isNotEmpty;

  /// Its PDF, unless it's an item or a bundled asset.
  FileRef? get pdf =>
      FileRef.inData(sections[ScoreSection.document]?.data, 'pdf');

  /// Its linked audio file, if any.
  FileRef? get audio =>
      FileRef.inData(sections[ScoreSection.audio]?.data, 'file');

  /// When any part last changed.
  DateTime get lastEdited => sections.values
      .map((v) => v.at)
      .fold(DateTime.utc(1970), (a, b) => a.isAfter(b) ? a : b);

  SideScore copyWith({
    String? uid,
    String? parent,
    Map<ScoreSection, SectionValue>? sections,
    Records? records,
  }) => SideScore(
    uid: uid ?? this.uid,
    title: title,
    parent: parent ?? this.parent,
    sections: sections ?? this.sections,
    records: records ?? this.records,
  );

  Map<String, Object?> toJson() => {
    'title': title,
    if (isItem) 'parent': parent,
    'parts': {for (final e in sections.entries) e.key.name: e.value.toJson()},
    'recs': ?switch (records) {
      null => null,
      final r => recordsToJson(r),
    },
  };
}

/// Where a library's [SideGroup.data] holds its setlist folders: their
/// order, and their own date (`at`).
const libraryFoldersKey = 'setlistFolders';

/// Where a setlist's [SideGroup.data] holds its notes (`Setlist.stickies`).
const setlistNotesKey = 'stickies';

/// A setlist, a library or a blank paper as one side has it.
class SideGroup {
  SideGroup({
    required this.uid,
    required this.name,
    required this.at,
    required this.data,
    this.recovered,
    this.records,
    String? key,
  }) : key = key ?? contentKey(_keyed(data));

  factory SideGroup.fromJson(String uid, Map<String, Object?> j) {
    final at =
        DateTime.tryParse(j['at'] as String? ?? '')?.toUtc() ??
        DateTime.utc(1970);
    final edited = DateTime.tryParse(j['edited'] as String? ?? '')?.toUtc();
    return SideGroup(
      uid: uid,
      name: j['name'] as String? ?? '',
      at: edited ?? at,
      recovered: edited == null ? null : at,
      data: ((j['d'] as Map?) ?? const {}).cast(),
      records: recordsFromJson(j['recs']),
      key: j['k'] as String?,
    );
  }

  final String uid;
  final String name;
  final DateTime at;

  /// When a setlist was last recovered from the Trash, or brought back by a
  /// sync: it wins over a deletion before that, but it's no edit.
  final DateTime? recovered;

  /// When each small part of it changed: see [SideScore.records].
  final Records? records;

  /// What a deletion has to be later than: [at], or [recovered].
  DateTime get lastEdited => switch (recovered) {
    final r? when r.isAfter(at) => r,
    _ => at,
  };

  SideGroup copyWith({
    DateTime? recovered,
    Map<String, Object?>? data,
    Records? records,
  }) => SideGroup(
    uid: uid,
    name: name,
    at: at,
    data: data ?? this.data,
    recovered: recovered ?? this.recovered,
    records: records ?? this.records,
    key: data == null ? key : null,
  );

  /// A setlist: its fields and `entries` ({u: score uid, t: title, n: slot
  /// note}); a library: its name, any `categories` and
  /// its setlist folders ([libraryFoldersKey]); a paper: its name, when it
  /// was added, its pages and its [pdf].
  final Map<String, Object?> data;
  final String key;

  /// A blank paper's PDF; null when that side is missing the file.
  FileRef? get pdf => FileRef.inData(data, 'pdf');

  /// A setlist's notes, as saved (`SetlistNote`): one about a piece has the
  /// uid of its `score`.
  List<Map<String, Object?>> get setlistNotes => [
    for (final n in (data[setlistNotesKey] as List?) ?? const [])
      (n as Map).cast(),
  ];

  /// A setlist's entries, in running order.
  List<Map<String, Object?>> get entries => [
    for (final e in (data['entries'] as List?) ?? const []) (e as Map).cast(),
  ];

  Map<String, Object?> toJson() => {
    'name': name,
    'at': lastEdited.toUtc().toIso8601String(),
    if (lastEdited != at) 'edited': at.toUtc().toIso8601String(),
    'k': key,
    'd': data,
    'recs': ?switch (records) {
      null => null,
      final r => recordsToJson(r),
    },
  };
}

/// A group's [data] as fingerprinted: entries for a score count by its uid
/// alone (a renamed score doesn't change the setlist).
Map<String, Object?> _keyed(Map<String, Object?> data) {
  final entries = data['entries'];
  if (entries is! List) return data;
  return {
    ...data,
    'entries': [
      for (final e in entries)
        if (e is Map && e['u'] != null) {'u': e['u']} else e,
    ],
  };
}

/// One side's whole library as sync sees it: the live scores, setlists and
/// libraries by uid, the user's own blank papers (`OwnPapers`), what was
/// deleted and when, and the custom stamps the
/// scores' annotations use (by sync id, see `stamp_sync.dart`), the
/// names of the layers all scores share (by id, top first), and the
/// files still on their way there ([coming]). [trashed]: the scores in that
/// side's Trash, for when one comes back.
class Snapshot {
  Snapshot({
    Map<String, SideScore>? scores,
    Map<String, SideScore>? trashed,
    Map<String, DateTime>? goneScores,
    Map<String, String>? bookOf,
    Map<String, SideGroup>? setlists,
    Map<String, DateTime>? goneSetlists,
    Map<String, SideGroup>? libraries,
    Map<String, DateTime>? goneLibraries,
    Map<String, SideGroup>? papers,
    Map<String, DateTime>? gonePapers,
    Map<String, Map<String, Object?>>? stamps,
    Map<String, String>? layers,
    Set<String>? coming,
  }) : scores = scores ?? {},
       trashed = trashed ?? {},
       goneScores = goneScores ?? {},
       bookOf = bookOf ?? {},
       setlists = setlists ?? {},
       goneSetlists = goneSetlists ?? {},
       libraries = libraries ?? {},
       goneLibraries = goneLibraries ?? {},
       papers = papers ?? {},
       gonePapers = gonePapers ?? {},
       stamps = stamps ?? {},
       layers = layers ?? {},
       coming = coming ?? {};

  factory Snapshot.fromJson(Map<String, Object?> j) {
    Map<String, DateTime> gone(Object? m) => {
      for (final e in ((m as Map?) ?? const {}).entries)
        if (DateTime.tryParse(e.value as String? ?? '') case final t?)
          e.key as String: t.toUtc(),
    };
    Map<String, SideGroup> groups(Object? m) => {
      for (final e in ((m as Map?) ?? const {}).entries)
        e.key as String: SideGroup.fromJson(
          e.key as String,
          (e.value as Map).cast(),
        ),
    };
    Map<String, SideScore> scores(Object? m) => {
      for (final e in ((m as Map?) ?? const {}).entries)
        e.key as String: SideScore.fromJson(
          e.key as String,
          (e.value as Map).cast(),
        ),
    };
    return Snapshot(
      scores: scores(j['scores']),
      trashed: scores(j['trashed']),
      goneScores: gone(j['goneScores']),
      bookOf: {...((j['bookOf'] as Map?) ?? const {}).cast()},
      setlists: groups(j['setlists']),
      goneSetlists: gone(j['goneSetlists']),
      libraries: groups(j['libraries']),
      goneLibraries: gone(j['goneLibraries']),
      papers: groups(j['papers']),
      gonePapers: gone(j['gonePapers']),
      stamps: {
        for (final e in ((j['stamps'] as Map?) ?? const {}).entries)
          e.key as String: (e.value as Map).cast(),
      },
      layers: ((j['layers'] as Map?) ?? const {}).cast(),
      coming: {...((j['coming'] as List?) ?? const []).whereType<String>()},
    );
  }

  /// Format name and version: a newer version than this app reads is
  /// refused ("update the app").
  static const format = 'encore-sync';

  /// 5: records of every small part ([SideScore.records]). Written by 4,
  /// it's read as having none. 6: a setlist's notes, which an earlier
  /// version would take out.
  static const version = 6;

  final Map<String, SideScore> scores;
  final Map<String, SideScore> trashed;
  final Map<String, DateTime> goneScores;

  /// Which book those of [goneScores] that were pieces were from, where a
  /// device still knows.
  final Map<String, String> bookOf;
  final Map<String, SideGroup> setlists;
  final Map<String, DateTime> goneSetlists;
  final Map<String, SideGroup> libraries;
  final Map<String, DateTime> goneLibraries;
  final Map<String, SideGroup> papers;
  final Map<String, DateTime> gonePapers;
  final Map<String, Map<String, Object?>> stamps;
  final Map<String, String> layers;

  /// The parts ([comingPart]) whose file that side is still downloading
  /// from its backup: what they hold can't be compared yet.
  final Set<String> coming;

  static String comingPart(String uid, ScoreSection section) =>
      '$uid/${section.name}';

  bool isComing(String uid, ScoreSection section) =>
      coming.contains(comingPart(uid, section));

  bool get isEmpty => scores.isEmpty && setlists.isEmpty;

  /// A copy whose maps can change without changing this one.
  Snapshot copy() => Snapshot(
    scores: {...scores},
    trashed: {...trashed},
    goneScores: {...goneScores},
    bookOf: {...bookOf},
    setlists: {...setlists},
    goneSetlists: {...goneSetlists},
    libraries: {...libraries},
    goneLibraries: {...goneLibraries},
    papers: {...papers},
    gonePapers: {...gonePapers},
    stamps: {...stamps},
    layers: {...layers},
    coming: {...coming},
  );

  /// Every file the scores and papers use, by hash.
  Map<String, FileRef> get files => {
    for (final s in scores.values)
      for (final f in [s.pdf, s.audio].nonNulls) f.hash: f,
    for (final p in papers.values) ?p.pdf?.hash: ?p.pdf,
  };

  Map<String, Object?> toJson() {
    Map<String, String> gone(Map<String, DateTime> m) => {
      for (final e in m.entries) e.key: e.value.toUtc().toIso8601String(),
    };
    return {
      'format': format,
      'version': version,
      'scores': {for (final e in scores.entries) e.key: e.value.toJson()},
      if (trashed.isNotEmpty)
        'trashed': {for (final e in trashed.entries) e.key: e.value.toJson()},
      'goneScores': gone(goneScores),
      if (bookOf.isNotEmpty) 'bookOf': bookOf,
      'setlists': {for (final e in setlists.entries) e.key: e.value.toJson()},
      'goneSetlists': gone(goneSetlists),
      'libraries': {for (final e in libraries.entries) e.key: e.value.toJson()},
      'goneLibraries': gone(goneLibraries),
      'papers': {for (final e in papers.entries) e.key: e.value.toJson()},
      'gonePapers': gone(gonePapers),
      'stamps': stamps,
      'layers': layers,
      if (coming.isNotEmpty) 'coming': [...coming],
    };
  }
}
