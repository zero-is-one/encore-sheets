import '../../../core/models/score.dart';

/// The scores one leader shared in one session.
class SharedSession {
  SharedSession({required this.id, required this.leader, required this.keep});

  factory SharedSession.fromJson(Map<String, Object?> j) =>
      SharedSession(
          id: j['id'] as String? ?? '',
          leader: j['leader'] as String? ?? '',
          keep: j['keep'] == true,
        )
        ..over = j['over'] == true
        ..left = j['left'] == true
        ..answered = j['answered'] == true
        ..removed = (j['removed'] as num?)?.toInt() ?? 0
        ..ownKept = j['own'] == true
        ..entries.addAll([
          for (final e in (j['scores'] as List?) ?? const [])
            if (e is Map) SharedEntry.fromJson(e.cast()),
        ]);

  /// Made by the leader, the same for everyone in the session.
  final String id;
  String leader;

  /// The leader lets players keep the scores.
  bool keep;

  final List<SharedEntry> entries = [];

  /// It has ended, because the player [left] or the leader ended it.
  bool over = false;
  bool left = false;

  /// The player has answered what came of it.
  bool answered = false;

  /// How many scores were removed at the end, and whether the player had
  /// markings on them, kept for next time.
  int removed = 0;
  bool ownKept = false;

  SharedEntry? entryFor(String uid) =>
      entries.where((e) => e.uid == uid && !e.leaving).firstOrNull;

  /// Whether a newer version of the same score came after [e].
  bool replaced(SharedEntry e) =>
      !identical(entries.lastWhere((o) => o.uid == e.uid, orElse: () => e), e);

  Map<String, Object?> toJson() => {
    'id': id,
    'leader': leader,
    'keep': keep,
    'over': over,
    'left': left,
    'answered': answered,
    'removed': removed,
    'own': ownKept,
    'scores': [for (final e in entries) e.toJson()],
  };
}

/// One shared score.
class SharedEntry {
  SharedEntry({
    required this.score,
    required this.key,
    required this.hash,
    required this.extraHash,
    required this.leaderLayers,
    required this.myLayer,
  });

  factory SharedEntry.fromJson(Map<String, Object?> j) =>
      SharedEntry(
          score: Score.fromJson((j['score']! as Map).cast()),
          key: j['key'] as String? ?? '',
          hash: j['hash'] as String? ?? '',
          extraHash: j['extra'] as String? ?? '',
          leaderLayers: {
            for (final l in (j['layers'] as List?) ?? const [])
              if (l is int) l,
          },
          myLayer: j['mine'] as int?,
        )
        ..leaving = j['leaving'] == true
        ..passedOn = j['passed'] == true
        ..keptAs = j['kept'] as int?;

  /// As the reader opens it: a negative id, and the leader's uid.
  final Score score;
  int get id => score.id;
  String get uid => score.uid;

  /// What music it is (`PdfKey`), and the fingerprint of the PDF here: the
  /// same, except for an item, which comes as a PDF of only its pages.
  final String key;
  final String hash;

  /// Fingerprint of the details and markings the leader sent with it.
  final String extraHash;

  /// Layers the leader's ink is on, and the player's own above them.
  final Set<int> leaderLayers;
  final int? myLayer;

  /// To be removed as soon as no reader shows it.
  bool leaving = false;

  /// The player's own markings on it went on to a newer copy of it: that
  /// one's are kept, not these.
  bool passedOn = false;

  /// The library's id for it, once the player kept it.
  int? keptAs;

  Map<String, Object?> toJson() => {
    'score': score.toJson(),
    'key': key,
    'hash': hash,
    'extra': extraHash,
    'layers': [...leaderLayers],
    'mine': ?myLayer,
    'leaving': leaving,
    if (passedOn) 'passed': true,
    'kept': ?keptAs,
  };
}
