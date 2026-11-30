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
    notes: j['notes'] as String? ?? '',
    perform: j['perform'] as bool? ?? false,
    playOrder: j['playOrder'] as String? ?? 'manual',
    placeholders: [
      for (final p in (j['placeholders'] as List?) ?? const [])
        (index: (p as Map)['index'] as int, note: p['note'] as String? ?? ''),
    ],
    playedAt: DateTime.tryParse(j['playedAt'] as String? ?? ''),
  );

  const Setlist({
    required this.id,
    required this.name,
    required this.meta,
    required this.scoreIds,
    this.folder = '',
    this.notes = '',
    this.perform = false,
    this.playOrder = 'manual',
    this.placeholders = const [],
    this.playedAt,
  });

  final String id;
  final String name;

  /// Short label under the name ("Apr 12", "Weekly").
  final String meta;
  final List<int> scoreIds;
  final String folder;
  final String notes;

  /// Play opens it in performance mode.
  final bool perform;

  /// How the running order was last arranged (a `PlayOrder` name).
  final String playOrder;

  /// Empty slots, by their index in the running order.
  final List<SetlistPlaceholder> placeholders;
  final DateTime? playedAt;

  /// The setlist currently being played (shown as LIVE / "Continue setlist").
  bool get active => Library.shared.activeSetlistId == id;

  /// 1-based position of the score that is up now (active setlist only).
  int get position => active ? Library.shared.activePosition : 1;

  /// Its scores, leaving out any no longer in the library.
  List<Score> get scores => [
    for (final id in scoreIds) ?Library.shared.tryById(id),
  ];

  int get minutes => scores.fold(0, (sum, s) => sum + s.minutes);

  Setlist copyWith({
    String? id,
    String? name,
    String? meta,
    List<int>? scoreIds,
    String? folder,
    String? notes,
    bool? perform,
    String? playOrder,
    List<SetlistPlaceholder>? placeholders,
    DateTime? playedAt,
  }) => Setlist(
    id: id ?? this.id,
    name: name ?? this.name,
    meta: meta ?? this.meta,
    scoreIds: scoreIds ?? this.scoreIds,
    folder: folder ?? this.folder,
    notes: notes ?? this.notes,
    perform: perform ?? this.perform,
    playOrder: playOrder ?? this.playOrder,
    placeholders: placeholders ?? this.placeholders,
    playedAt: playedAt ?? this.playedAt,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'meta': meta,
    'scoreIds': scoreIds,
    'folder': folder,
    'notes': notes,
    'perform': perform,
    'playOrder': playOrder,
    'placeholders': [
      for (final p in placeholders) {'index': p.index, 'note': p.note},
    ],
    'playedAt': playedAt?.toIso8601String(),
  };
}
