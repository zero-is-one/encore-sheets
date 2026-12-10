import '../l10n/l10n.dart';
import '../library/library.dart';
import 'relative_time.dart';
import 'score_section.dart';

/// One score in the library: its metadata and where its PDF lives.
class Score {
  factory Score.fromJson(Map<String, Object?> j) => Score(
    id: j['id']! as int,
    title: j['title'] as String? ?? 'Untitled',
    composer: j['composer'] as String? ?? '',
    era: j['era'] as String? ?? '',
    pages: j['pages'] as int? ?? 1,
    tags: [...?(j['tags'] as List?)?.cast<String>()],
    categories: {
      for (final e in ((j['categories'] as Map?) ?? const {}).entries)
        e.key as String: [...(e.value as List).cast<String>()],
    },
    libraries: [...?(j['libraries'] as List?)?.cast<String>()],
    openedAt: DateTime.tryParse(j['openedAt'] as String? ?? ''),
    addedAt: DateTime.tryParse(j['addedAt'] as String? ?? ''),
    annotated: j['annotated'] as bool? ?? false,
    rating: j['rating'] as int? ?? 0,
    difficulty: j['difficulty'] as int? ?? 0,
    keySignature: j['key'] as String? ?? '',
    seconds: j['seconds'] as int?,
    file: j['file'] as String?,
    uid: j['uid'] as String? ?? '',
    updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? ''),
    parent: j['parent'] as String? ?? '',
    from: j['from'] as int? ?? 0,
    to: j['to'] as int? ?? 0,
    edited: {
      for (final e in ((j['edited'] as Map?) ?? const {}).entries)
        ?ScoreSection.values.asNameMap()[e.key]:
            DateTime.tryParse(e.value as String? ?? '') ?? DateTime.utc(1970),
    },
  );

  const Score({
    required this.id,
    required this.title,
    this.composer = '',
    this.era = '',
    this.pages = 1,
    this.tags = const [],
    this.categories = const {},
    this.libraries = const [],
    this.openedAt,
    this.addedAt,
    this.annotated = false,
    this.rating = 0,
    this.difficulty = 0,
    this.keySignature = '',
    this.seconds,
    this.file,
    this.uid = '',
    this.updatedAt,
    this.parent = '',
    this.from = 0,
    this.to = 0,
    this.edited = const {},
  });

  final int id;
  final String title;

  final String composer;

  /// Genre or era ("Baroque").
  final String era;
  final int pages;
  final List<String> tags;

  /// Its values in each category ([ScoreCategory]), by category uid.
  final Map<String, List<String>> categories;

  /// Uids of the libraries it belongs to ([MusicLibrary]); empty: only in
  /// All Libraries.
  final List<String> libraries;

  /// When the score was last opened in the reader (null: never).
  final DateTime? openedAt;
  final DateTime? addedAt;

  /// Has ink on any page.
  final bool annotated;

  /// 0–5 stars, 0–3 difficulty (0: not set).
  final int rating;
  final int difficulty;
  final String keySignature;

  /// Performance length set by hand (null: estimated from the pages).
  final int? seconds;

  /// The PDF, relative to the library folder ("scores/12.pdf"), or an
  /// asset ("asset:assets/…"). Null for the bundled test score.
  final String? file;

  /// Permanent id shared by every device the library syncs to (the int
  /// [id] is this device's own). Empty until the library assigns one.
  final String uid;

  /// When the library last changed this score's details (null: never
  /// since sync began tracking it).
  final DateTime? updatedAt;

  /// An item: a piece inside another score's PDF, made from one of its
  /// bookmarks. [parent] is that score's uid ('' for a score with its own
  /// PDF), and [from]–[to] the 0-based pages of the parent it shows.
  final String parent;
  final int from;
  final int to;

  /// When each part last changed here (see [ScoreSection]). Scores saved
  /// before parts were dated get every part set to [updatedAt] when the
  /// library loads them.
  final Map<ScoreSection, DateTime> edited;

  /// When [section] last changed: its own time, else [updatedAt], else
  /// [addedAt].
  DateTime editedAt(ScoreSection section) =>
      edited[section] ?? updatedAt ?? addedAt ?? DateTime.utc(1970);

  /// The latest of [editedAt] over every part.
  DateTime get lastEdited =>
      ScoreSection.values.map(editedAt).reduce((a, b) => a.isAfter(b) ? a : b);

  /// [edited] with [sections] set to [at].
  Score stamped(Iterable<ScoreSection> sections, DateTime at) =>
      copyWith(edited: {...edited, for (final s in sections) s: at});

  /// A piece inside another score's PDF (see [parent]).
  bool get isItem => parent.isNotEmpty;

  /// Its values in category [uid] (none if it has none).
  List<String> valuesIn(String uid) => categories[uid] ?? const [];

  /// This score with [values] as its values in category [uid].
  Score withCategory(String uid, List<String> values) => copyWith(
    categories: {
      for (final e in categories.entries)
        if (e.key != uid) e.key: e.value,
      if (values.isNotEmpty) uid: values,
    },
  );

  /// The composers: [composer] split at commas ("Rodgers, Hammerstein").
  List<String> get composers => splitValues(composer);

  /// The genres: [era] split at commas.
  List<String> get genres => splitValues(era);

  /// Currently open in the reader.
  bool get open => Library.shared.openId == id;

  /// "Now", "1h ago", "Yesterday"… in [l10n]'s language.
  String lastOpened(AppLocalizations l10n) =>
      open ? l10n.timeNow : relativeTime(l10n, openedAt);

  /// Performance length in seconds: as set, or about 54 s a page.
  int get lengthSeconds => seconds ?? ((pages * 0.9 + 0.6) * 60).round();

  /// Rough performance length.
  int get minutes => (lengthSeconds / 60).round();

  /// The first composer's surname, for sorting.
  String get composerSurname => switch (composers) {
    [final first, ...] => first.split(' ').last,
    _ => '',
  };

  Score copyWith({
    String? title,
    String? composer,
    String? era,
    int? pages,
    List<String>? tags,
    Map<String, List<String>>? categories,
    List<String>? libraries,
    DateTime? openedAt,
    bool? annotated,
    int? rating,
    int? difficulty,
    String? keySignature,
    int? seconds,
    bool clearSeconds = false,
    String? file,
    String? uid,
    DateTime? updatedAt,
    DateTime? addedAt,
    String? parent,
    int? from,
    int? to,
    Map<ScoreSection, DateTime>? edited,
  }) => Score(
    id: id,
    title: title ?? this.title,
    composer: composer ?? this.composer,
    era: era ?? this.era,
    pages: pages ?? this.pages,
    tags: tags ?? this.tags,
    categories: categories ?? this.categories,
    libraries: libraries ?? this.libraries,
    openedAt: openedAt ?? this.openedAt,
    addedAt: addedAt ?? this.addedAt,
    annotated: annotated ?? this.annotated,
    rating: rating ?? this.rating,
    difficulty: difficulty ?? this.difficulty,
    keySignature: keySignature ?? this.keySignature,
    seconds: clearSeconds ? null : seconds ?? this.seconds,
    file: file ?? this.file,
    uid: uid ?? this.uid,
    updatedAt: updatedAt ?? this.updatedAt,
    parent: parent ?? this.parent,
    from: from ?? this.from,
    to: to ?? this.to,
    edited: edited ?? this.edited,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'composer': composer,
    'era': era,
    'pages': pages,
    'tags': tags,
    if (categories.isNotEmpty) 'categories': categories,
    if (libraries.isNotEmpty) 'libraries': libraries,
    'openedAt': openedAt?.toIso8601String(),
    'addedAt': addedAt?.toIso8601String(),
    'annotated': annotated,
    'rating': rating,
    'difficulty': difficulty,
    'key': keySignature,
    'seconds': seconds,
    'file': file,
    'uid': uid,
    'updatedAt': updatedAt?.toIso8601String(),
    if (isItem) ...{'parent': parent, 'from': from, 'to': to},
    if (edited.isNotEmpty)
      'edited': {
        for (final e in edited.entries) e.key.name: e.value.toIso8601String(),
      },
  };
}

/// [text]'s comma-separated values, trimmed, leaving out empty ones.
List<String> splitValues(String text) => [
  for (final v in text.split(','))
    if (v.trim().isNotEmpty) v.trim(),
];
