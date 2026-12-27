import '../library/library.dart';
import 'score.dart';
import 'setlist_note.dart';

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
    notesColor: j['notesColor'] as int?,
    stickies: SetlistNote.listFromJson(j['stickies']),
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
    waiting: {
      for (final e in ((j['waiting'] as Map?) ?? const {}).entries)
        ?int.tryParse('${e.key}'): '${e.value}',
    },
  );

  const Setlist({
    required this.id,
    required this.name,
    required this.meta,
    required this.scoreIds,
    this.folder = '',
    this.library = '',
    this.notes = '',
    this.notesColor,
    this.stickies = const [],
    this.perform = false,
    this.playOrder = 'manual',
    this.placeholders = const [],
    this.playedAt,
    this.addedAt,
    this.uid = '',
    this.updatedAt,
    this.waiting = const {},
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

  /// Its program notes: the oldest note about all of it, on paper
  /// [notesColor] (null: yellow) in the practice tools' Notes.
  final String notes;
  final int? notesColor;

  /// Its other notes, about one piece in it or all of it.
  final List<SetlistNote> stickies;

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

  /// Empty slots made by sync for a score this device doesn't have yet:
  /// slot index → that score's uid. The score fills the slot when it
  /// arrives.
  final Map<int, String> waiting;

  /// The setlist currently being played (open in the reader, shown as OPEN).
  bool get active => Library.shared.activeSetlistId == id;

  /// 1-based position of the score that is up now (active setlist only).
  int get position => active ? Library.shared.activePosition : 1;

  /// Its scores, leaving out any no longer in the library. One in the Trash
  /// keeps its slot in [scoreIds], for when it's recovered, but shows
  /// nowhere: what the user sees or plays goes by this, [count],
  /// [placeOf] and [availableEntries], not by [scoreIds].
  List<Score> get scores => [for (final entry in availableEntries) entry.score];

  /// Playable entries and their original slots, including repeated scores.
  ///
  /// Worked out once per setlist while the library stays as it is: rows
  /// ask for it (and [scores], [minutes], [pages]) on every build.
  List<({int slot, Score score})> get availableEntries {
    final library = Library.shared;
    final scores = library.scores;
    final revision = library.revision;
    final kept = _entries[this];
    if (kept != null &&
        identical(kept.library, library) &&
        identical(kept.scores, scores) &&
        kept.revision == revision) {
      return kept.entries;
    }
    final entries = List<({int slot, Score score})>.unmodifiable([
      for (final (slot, id) in scoreIds.indexed)
        if (library.liveScore(id) case final score?) (slot: slot, score: score),
    ]);
    _entries[this] = (
      library: library,
      scores: scores,
      revision: revision,
      entries: entries,
    );
    return entries;
  }

  static final _entries =
      Expando<
        ({
          Library library,
          List<Score> scores,
          int revision,
          List<({int slot, Score score})> entries,
        })
      >();

  /// How many scores it shows.
  int get count => availableEntries.length;

  /// Which of its scores is the one at [slot], from 1, and of how many. (One
  /// that went to the Trash while it's being read still counts.)
  ({int number, int of}) placeOf(int slot) {
    if (slot < 0) return (number: 0, of: count);
    final before = availableEntries.where((e) => e.slot < slot).length;
    final here = availableEntries.any((e) => e.slot == slot);
    return (number: before + 1, of: count + (here ? 0 : 1));
  }

  /// Resume on the stored slot, or the closest remaining entry after it.
  ({int slot, Score score})? get resumeEntry => entryFrom(position - 1);

  /// Where playing it from the top starts.
  ({int slot, Score score})? get firstEntry => entryFrom(0);

  /// The first entry from [slot] on whose PDF is here, else the last one
  /// before it. With no PDF here at all, the entry at [slot].
  ({int slot, Score score})? entryFrom(int slot) {
    final entries = availableEntries;
    if (entries.isEmpty) return null;
    bool here(({int slot, Score score}) e) => !Library.isMissing(e.score);
    final on = entries.where((e) => e.slot >= slot);
    return on.where(here).firstOrNull ??
        entries.reversed.where(here).firstOrNull ??
        on.firstOrNull ??
        entries.last;
  }

  /// Total length: the scores' seconds added up, then rounded once
  /// (rounding each score first drifts on long setlists). Null unless
  /// every score has a length set.
  int? get minutes {
    var total = 0;
    for (final s in scores) {
      final seconds = s.seconds;
      if (seconds == null) return null;
      total += seconds;
    }
    return scores.isEmpty ? null : (total / 60).round();
  }

  /// Total page count of the available scores.
  int get pages => scores.fold(0, (sum, s) => sum + s.pages);

  /// [neverPlayed] clears [playedAt] (for a copy).
  Setlist copyWith({
    String? id,
    String? name,
    String? meta,
    List<int>? scoreIds,
    String? folder,
    String? library,
    String? notes,
    int? Function()? notesColor,
    List<SetlistNote>? stickies,
    bool? perform,
    String? playOrder,
    List<SetlistPlaceholder>? placeholders,
    DateTime? playedAt,
    bool neverPlayed = false,
    DateTime? addedAt,
    String? uid,
    DateTime? updatedAt,
    Map<int, String>? waiting,
  }) => Setlist(
    id: id ?? this.id,
    name: name ?? this.name,
    meta: meta ?? this.meta,
    scoreIds: scoreIds ?? this.scoreIds,
    folder: folder ?? this.folder,
    library: library ?? this.library,
    notes: notes ?? this.notes,
    notesColor: notesColor == null ? this.notesColor : notesColor(),
    stickies: stickies ?? this.stickies,
    perform: perform ?? this.perform,
    playOrder: playOrder ?? this.playOrder,
    placeholders: placeholders ?? this.placeholders,
    playedAt: neverPlayed ? null : playedAt ?? this.playedAt,
    addedAt: addedAt ?? this.addedAt,
    uid: uid ?? this.uid,
    updatedAt: updatedAt ?? this.updatedAt,
    waiting: waiting ?? this.waiting,
  );

  /// The running order: each entry a score id, or an empty slot's index
  /// in [placeholders].
  List<({int? scoreId, SetlistPlaceholder? slot})> get runningOrder {
    final ids = [...scoreIds];
    final slots = {for (final p in placeholders) p.index: p};
    final total = ids.length + slots.length;
    return [
      for (var i = 0; i < total; i++)
        if (slots[i] case final p?)
          (scoreId: null, slot: p)
        else if (ids.isNotEmpty)
          (scoreId: ids.removeAt(0), slot: null),
    ];
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'meta': meta,
    'scoreIds': scoreIds,
    'folder': folder,
    if (library.isNotEmpty) 'library': library,
    'notes': notes,
    'notesColor': ?notesColor,
    if (stickies.isNotEmpty) 'stickies': [for (final n in stickies) n.toJson()],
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
    if (waiting.isNotEmpty)
      'waiting': {for (final e in waiting.entries) '${e.key}': e.value},
  };
}
