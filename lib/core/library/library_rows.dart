part of 'library.dart';

// Scores, setlists and libraries as database rows ([db.LibraryDb]) and
// back. Dates are written and read exactly as library.json had them.

String? _date(DateTime? d) => d?.toIso8601String();
DateTime? _parse(String? s) => s == null ? null : DateTime.tryParse(s);

/// [s]'s row, with [trashedAt] when it's in the Trash.
db.ScoresCompanion _scoreRow(Score s, double sortKey, DateTime? trashedAt) {
  String? edited(ScoreSection section) => _date(s.edited[section]);
  return db.ScoresCompanion.insert(
    id: drift.Value(s.id),
    uid: s.uid,
    title: s.title,
    composer: drift.Value(s.composer),
    era: drift.Value(s.era),
    pages: drift.Value(s.pages),
    openedAt: drift.Value(_date(s.openedAt)),
    addedAt: drift.Value(_date(s.addedAt)),
    annotated: drift.Value(s.annotated),
    rating: drift.Value(s.rating),
    difficulty: drift.Value(s.difficulty),
    keySignature: drift.Value(s.keySignature),
    seconds: drift.Value(s.seconds),
    file: drift.Value(s.file),
    updatedAt: drift.Value(_date(s.updatedAt)),
    parent: drift.Value(s.parent),
    fromPage: drift.Value(s.from),
    toPage: drift.Value(s.to),
    editedDocument: drift.Value(edited(ScoreSection.document)),
    editedDetails: drift.Value(edited(ScoreSection.details)),
    editedGroups: drift.Value(edited(ScoreSection.groups)),
    editedDisplay: drift.Value(edited(ScoreSection.display)),
    editedMidi: drift.Value(edited(ScoreSection.midi)),
    editedAnnotations: drift.Value(edited(ScoreSection.annotations)),
    editedAudio: drift.Value(edited(ScoreSection.audio)),
    trashedAt: drift.Value(_date(trashedAt)),
    sortKey: sortKey,
  );
}

/// The score in [r], with its [tags], [categories] (by category uid) and
/// [libraries] (from their own tables).
Score _scoreOf(
  db.ScoreRow r, {
  required List<String> tags,
  required Map<String, List<String>> categories,
  required List<String> libraries,
}) {
  final edited = <ScoreSection, DateTime>{
    for (final (section, at) in [
      (ScoreSection.document, r.editedDocument),
      (ScoreSection.details, r.editedDetails),
      (ScoreSection.groups, r.editedGroups),
      (ScoreSection.display, r.editedDisplay),
      (ScoreSection.midi, r.editedMidi),
      (ScoreSection.annotations, r.editedAnnotations),
      (ScoreSection.audio, r.editedAudio),
    ])
      section: ?_parse(at),
  };
  return Score(
    id: r.id,
    uid: r.uid,
    title: r.title,
    composer: r.composer,
    era: r.era,
    pages: r.pages,
    tags: tags,
    categories: categories,
    libraries: libraries,
    openedAt: _parse(r.openedAt),
    addedAt: _parse(r.addedAt),
    annotated: r.annotated,
    rating: r.rating,
    difficulty: r.difficulty,
    keySignature: r.keySignature,
    seconds: r.seconds,
    file: r.file,
    updatedAt: _parse(r.updatedAt),
    parent: r.parent,
    from: r.fromPage,
    to: r.toPage,
    edited: edited,
  );
}

/// [l]'s row, with [trashedAt] when it's in the Trash.
db.SetlistsCompanion _setlistRow(
  Setlist l,
  double sortKey,
  DateTime? trashedAt,
) => db.SetlistsCompanion.insert(
  id: l.id,
  uid: l.uid,
  name: l.name,
  meta: drift.Value(l.meta),
  folder: drift.Value(l.folder),
  library: drift.Value(l.library),
  notes: drift.Value(l.notes),
  notesColor: drift.Value(l.notesColor),
  stickies: drift.Value(jsonEncode([for (final n in l.stickies) n.toJson()])),
  perform: drift.Value(l.perform),
  playOrder: drift.Value(l.playOrder),
  placeholders: drift.Value(
    jsonEncode([
      for (final p in l.placeholders) {'index': p.index, 'note': p.note},
    ]),
  ),
  waiting: drift.Value(
    jsonEncode({for (final e in l.waiting.entries) '${e.key}': e.value}),
  ),
  playedAt: drift.Value(_date(l.playedAt)),
  addedAt: drift.Value(_date(l.addedAt)),
  updatedAt: drift.Value(_date(l.updatedAt)),
  trashedAt: drift.Value(_date(trashedAt)),
  sortKey: sortKey,
);

/// The setlist in [r], playing [scoreIds] in that order.
Setlist _setlistOf(db.SetlistRow r, List<int> scoreIds) => Setlist(
  id: r.id,
  uid: r.uid,
  name: r.name,
  meta: r.meta,
  scoreIds: scoreIds,
  folder: r.folder,
  library: r.library,
  notes: r.notes,
  notesColor: r.notesColor,
  stickies: SetlistNote.listFromJson(jsonDecode(r.stickies)),
  perform: r.perform,
  playOrder: r.playOrder,
  placeholders: [
    for (final p in jsonDecode(r.placeholders) as List)
      (index: (p as Map)['index'] as int, note: p['note'] as String? ?? ''),
  ],
  waiting: {
    for (final e in (jsonDecode(r.waiting) as Map).entries)
      ?int.tryParse('${e.key}'): '${e.value}',
  },
  playedAt: _parse(r.playedAt),
  addedAt: _parse(r.addedAt),
  updatedAt: _parse(r.updatedAt),
);
