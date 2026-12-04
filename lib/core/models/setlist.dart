import '../library/library.dart';
import 'score.dart';

/// A slot in a saved setlist that has no score yet ("Hymn TBC").
typedef SetlistPlaceholder = ({int index, String note});

class Setlist {
  factory Setlist.fromJson(Map<String, Object?> j) => Setlist(
    id: j['id']! as String,
    name: j['name'] as String? ?? 'Setlist',
    meta: j['meta'] as String? ?? '',
    scoreIds: [...?(j['scoreIds'] as List?)?.cast<int>()],
    folder: j['folder'] as String? ?? '',
    library: j['library'] as String? ?? '',
    notes: j['notes'] as String? ?? '',
    perform: j['perform'] as bool? ?? false,
    playOrder: j['playOrder'] as String? ?? 'manual',
    placeholders: [
      for (final p in (j['placeholders'] as List?) ?? const [])
        (index: (p as Map)['index'] as int, note: p['note'] as String? ?? ''),
    ],
    playedAt: DateTime.tryParse(j['playedAt'] as String? ?? ''),
    addedAt: DateTime.tryParse(j['addedAt'] as String? ?? ''),
    uid: j['uid'] as String? ?? '',
    updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? ''),
  );

  const Setlist({
    required this.id,
    required this.name,
    required this.meta,
    required this.scoreIds,
    this.folder = '',
    this.library = '',
    this.notes = '',
    this.perform = false,
    this.playOrder = 'manual',
    this.placeholders = const [],
    this.playedAt,
    this.addedAt,
    this.uid = '',
    this.updatedAt,
  });

  final String id;
  final String name;

  /// Short label under the name ("Apr 12", "Weekly").
  final String meta;
  final List<int> scoreIds;
  final String folder;

  /// Uid of the library it (and so its [folder]) belongs to; empty: only
  /// in All Libraries.
  final String library;
  final String notes;

  /// Play opens it in performance mode.
  final bool perform;

  /// How the running order was last arranged (a `PlayOrder` name).
  final String playOrder;

  /// Empty slots, by their index in the running order.
  final List<SetlistPlaceholder> placeholders;
  final DateTime? playedAt;

  /// When it was made (null: made before setlists recorded it).
  final DateTime? addedAt;

  /// Permanent id shared by every device the library syncs to. Empty
  /// until the library assigns one.
  final String uid;

  /// When the library last changed it (null: not since sync began).
  final DateTime? updatedAt;

  /// The setlist currently being played (open in the reader, shown as OPEN).
  bool get active => Library.shared.activeSetlistId == id;

  /// 1-based position of the score that is up now (active setlist only).
  int get position => active ? Library.shared.activePosition : 1;

  /// Its scores, leaving out any no longer in the library.
  List<Score> get scores => [for (final entry in availableEntries) entry.score];

  /// Playable entries and their original slots, including repeated scores.
  List<({int slot, Score score})> get availableEntries => [
    for (final (slot, id) in scoreIds.indexed)
      if (Library.shared.tryById(id) case final score?)
        (slot: slot, score: score),
  ];

  /// Resume on the stored slot, or the closest remaining entry after it.
  ({int slot, Score score})? get resumeEntry {
    final entries = availableEntries;
    if (entries.isEmpty) return null;
    return entries.firstWhere(
      (entry) => entry.slot >= position - 1,
      orElse: () => entries.last,
    );
  }

  int get minutes => scores.fold(0, (sum, s) => sum + s.minutes);

  Setlist copyWith({
    String? id,
    String? name,
    String? meta,
    List<int>? scoreIds,
    String? folder,
    String? library,
    String? notes,
    bool? perform,
    String? playOrder,
    List<SetlistPlaceholder>? placeholders,
    DateTime? playedAt,
    DateTime? addedAt,
    String? uid,
    DateTime? updatedAt,
  }) => Setlist(
    id: id ?? this.id,
    name: name ?? this.name,
    meta: meta ?? this.meta,
    scoreIds: scoreIds ?? this.scoreIds,
    folder: folder ?? this.folder,
    library: library ?? this.library,
    notes: notes ?? this.notes,
    perform: perform ?? this.perform,
    playOrder: playOrder ?? this.playOrder,
    placeholders: placeholders ?? this.placeholders,
    playedAt: playedAt ?? this.playedAt,
    addedAt: addedAt ?? this.addedAt,
    uid: uid ?? this.uid,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'meta': meta,
    'scoreIds': scoreIds,
    'folder': folder,
    if (library.isNotEmpty) 'library': library,
    'notes': notes,
    'perform': perform,
    'playOrder': playOrder,
    'placeholders': [
      for (final p in placeholders) {'index': p.index, 'note': p.note},
    ],
    'playedAt': playedAt?.toIso8601String(),
    // Left out when unknown, so older setlists sync unchanged.
    if (addedAt != null) 'addedAt': addedAt!.toIso8601String(),
    'uid': uid,
    'updatedAt': updatedAt?.toIso8601String(),
  };
}
