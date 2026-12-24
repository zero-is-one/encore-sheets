import '../../../core/models/score_section.dart';
import 'snapshot.dart';
import 'sync_event.dart';

/// The two sides of a sync: this device, and the other device, folder or
/// backup.
enum SyncSide {
  here,
  there;

  SyncSide get other => this == here ? there : here;
}

/// The kinds of change the sync screen shows as lanes.
enum Lane { newScores, details, annotations, midi, audio, groups, trash }

/// One score, setlist, library or paper in a lane.
typedef LaneItem = ({String uid, String title});

/// Setlists, libraries and the user's own blank papers.
enum GroupKind { setlist, library, paper }

/// One change to make on one side.
sealed class SyncOp {
  const SyncOp();

  factory SyncOp.fromJson(Map<String, Object?> j) {
    final kind = GroupKind.values.asNameMap()[j['kind']] ?? GroupKind.setlist;
    DateTime at() =>
        DateTime.tryParse(j['at'] as String? ?? '')?.toUtc() ??
        DateTime.utc(1970);
    return switch (j['op']) {
      'put' => PutScore(
        SideScore.fromJson(j['uid']! as String, (j['score']! as Map).cast()),
        isNew: j['new'] == true,
        keepsNewer: j['keep'] == true,
      ),
      'trash' => TrashScore(
        uid: j['uid']! as String,
        title: j['title'] as String? ?? '',
        at: at(),
      ),
      'reuid' => ReUid(from: j['from']! as String, to: j['to']! as String),
      'putGroup' => PutGroup(
        kind,
        SideGroup.fromJson(j['uid']! as String, (j['group']! as Map).cast()),
        isNew: j['new'] == true,
      ),
      'deleteGroup' => DeleteGroup(
        kind,
        uid: j['uid']! as String,
        name: j['name'] as String? ?? '',
        at: at(),
      ),
      _ => throw FormatException('Unknown sync change "${j['op']}"'),
    };
  }

  Map<String, Object?> toJson();
}

/// Adds score [score], or replaces the parts of it [score] carries.
class PutScore extends SyncOp {
  const PutScore(this.score, {required this.isNew, this.keepsNewer = false});

  final SideScore score;
  final bool isNew;

  /// A new score that side has in its Trash comes back with the parts that
  /// were changed later there. (Else it's replaced, as a backup asks for.)
  final bool keepsNewer;

  Set<ScoreSection> get sections => score.sections.keys.toSet();

  @override
  Map<String, Object?> toJson() => {
    'op': 'put',
    'uid': score.uid,
    'new': isNew,
    if (keepsNewer) 'keep': true,
    'score': score.toJson(),
  };
}

/// Moves score [uid] to the Trash (it was deleted [at]).
class TrashScore extends SyncOp {
  const TrashScore({
    required this.uid,
    required this.title,
    required this.at,
    this.parent = '',
  });

  final String uid;
  final String title;
  final DateTime at;

  /// The score a piece is from ('' otherwise). Only for the preview: it
  /// isn't sent.
  final String parent;

  @override
  Map<String, Object?> toJson() => {
    'op': 'trash',
    'uid': uid,
    'title': title,
    'at': at.toUtc().toIso8601String(),
  };
}

/// Score [from] is the same piece as the other side's [to]: it takes that
/// uid, so the two match from now on.
class ReUid extends SyncOp {
  const ReUid({required this.from, required this.to});

  final String from;
  final String to;

  @override
  Map<String, Object?> toJson() => {'op': 'reuid', 'from': from, 'to': to};
}

/// Adds or replaces a setlist, library or paper.
class PutGroup extends SyncOp {
  const PutGroup(this.kind, this.group, {required this.isNew});

  final GroupKind kind;
  final SideGroup group;
  final bool isNew;

  @override
  Map<String, Object?> toJson() => {
    'op': 'putGroup',
    'kind': kind.name,
    'uid': group.uid,
    'new': isNew,
    'group': group.toJson(),
  };
}

/// Deletes a setlist, library or paper (it was deleted [at]).
class DeleteGroup extends SyncOp {
  const DeleteGroup(
    this.kind, {
    required this.uid,
    required this.name,
    required this.at,
  });

  final GroupKind kind;
  final String uid;
  final String name;
  final DateTime at;

  @override
  Map<String, Object?> toJson() => {
    'op': 'deleteGroup',
    'kind': kind.name,
    'uid': uid,
    'name': name,
    'at': at.toUtc().toIso8601String(),
  };
}

/// Everything one side gets: its changes, the files they need and the
/// custom stamps their annotations use.
class SidePlan {
  SidePlan();

  factory SidePlan.fromJson(Map<String, Object?> j) => SidePlan()
    ..ops.addAll([
      for (final o in (j['ops'] as List?) ?? const [])
        SyncOp.fromJson((o as Map).cast()),
    ])
    ..files.addAll({
      for (final f in (j['files'] as List?) ?? const [])
        if (FileRef.fromJson((f as Map).cast()) case final r) r.hash: r,
    })
    ..stamps.addAll({
      for (final e in ((j['stamps'] as Map?) ?? const {}).entries)
        e.key as String: (e.value as Map).cast(),
    })
    ..layers.addAll(((j['layers'] as Map?) ?? const {}).cast())
    ..audio = j['audio'] != false
    ..oldTurns.addAll([...?(j['oldTurns'] as List?)?.cast<String>()]);

  final List<SyncOp> ops = [];

  /// Files this side needs to receive, by hash.
  final Map<String, FileRef> files = {};

  /// Custom stamps (by sync id) the annotations it gets use.
  final Map<String, Map<String, Object?>> stamps = {};

  /// Names of the shared layers (by id, top first) the annotations it gets
  /// are on, for those it doesn't have.
  final Map<String, String> layers = {};

  /// Whether tracks are compared: a score that gets other pages gets the
  /// page turns of its track with them.
  bool audio = true;

  /// Scores whose track was left out of it: the page turns they have are
  /// for the pages they had.
  final Set<String> oldTurns = {};

  bool get isEmpty => ops.isEmpty;

  /// The scores its changes touch; null when that can't be told one by one
  /// (a score's uid changes, and others name it).
  Set<String>? get touched => ops.any((o) => o is ReUid)
      ? null
      : {
          for (final o in ops)
            if (o is PutScore) o.score.uid,
        };

  /// How many changes the sync screen counts: one per score, setlist,
  /// library or paper touched.
  int get changes => ops.where((o) => o is! ReUid).length;

  /// What's in each lane, for the sync screen.
  Map<Lane, List<LaneItem>> get lanes {
    final out = {for (final l in Lane.values) l: <LaneItem>[]};
    for (final op in ops) {
      switch (op) {
        case PutScore(isNew: true, :final score):
          out[Lane.newScores]!.add((uid: score.uid, title: score.title));
        case PutScore(:final score):
          for (final s in score.sections.keys.map(laneOf).toSet()) {
            out[s]!.add((uid: score.uid, title: score.title));
          }
        case TrashScore(:final uid, :final title):
          out[Lane.trash]!.add((uid: uid, title: title));
        case PutGroup(:final group):
          out[Lane.groups]!.add((uid: group.uid, title: group.name));
        case DeleteGroup(:final uid, :final name):
          out[Lane.groups]!.add((uid: uid, title: name));
        case ReUid():
          break;
      }
    }
    return out;
  }

  Map<String, Object?> toJson() => {
    'ops': [for (final o in ops) o.toJson()],
    'files': [for (final f in files.values) f.toJson()],
    'stamps': stamps,
    'layers': layers,
    if (!audio) 'audio': false,
    if (oldTurns.isNotEmpty) 'oldTurns': [...oldTurns],
  };
}

/// The lane a change to [section] shows in.
Lane laneOf(ScoreSection section) => switch (section) {
  ScoreSection.document || ScoreSection.details => Lane.details,
  ScoreSection.groups => Lane.groups,
  // Only a date, never compared.
  ScoreSection.display => Lane.details,
  ScoreSection.midi => Lane.midi,
  ScoreSection.annotations => Lane.annotations,
  ScoreSection.audio => Lane.audio,
};

/// A score whose two sides show different pages. [to]: the side that gets
/// the other's; null when each keeps its own. [had]: the score and its
/// pieces as each side has them, by uid. [lost]: the pieces that go to the
/// Trash there only because the pages it gets are without theirs.
class OtherPages {
  const OtherPages({required this.to, required this.had, this.lost = const {}});

  final SyncSide? to;
  final Map<SyncSide, Map<String, SideScore>> had;
  final Set<String> lost;
}

/// The libraries a side has before a sync, what's in them of the scores and
/// setlists it changes there, and all its scores' details, by uid.
class Shelves {
  final Map<String, SideGroup> libraries = {};
  final Map<String, SectionValue> details = {};
  final Map<String, Set<String>> scores = {};
  final Map<String, SideGroup> setlists = {};
}

/// What a sync will do to each side.
class SyncPlan {
  SyncPlan({this.thereIsFolder = false});

  /// The other side is a cloud folder, not a device.
  final bool thereIsFolder;

  final SidePlan here = SidePlan();
  final SidePlan there = SidePlan();

  /// Differences still waiting for an answer (a preview made without
  /// asking).
  int unanswered = 0;

  /// Scores both sides marked since the last sync: the version that isn't
  /// shown goes on a hidden layer.
  final Set<String> keptInk = {};

  /// Scores on each side whose markings, newer than what they get, would be
  /// replaced.
  final Map<SyncSide, Set<String>> replacedInk = {
    for (final s in SyncSide.values) s: {},
  };

  /// What was settled by comparing the two sides' dates, so by their
  /// clocks.
  final Set<({Lane lane, String uid})> byClock = {};

  /// Scores that don't show the same pages on both sides, by uid.
  final Map<String, OtherPages> otherPages = {};

  /// The categories of a library that took another uid on each side: the
  /// other side has one of the same name.
  final Map<SyncSide, List<({String library, String from, String to})>>
  categoryUids = {for (final s in SyncSide.values) s: []};

  /// Each side's scores with values in those, under the new uids, by uid.
  final Map<SyncSide, Map<String, SideScore>> renamedValues = {
    for (final s in SyncSide.values) s: {},
  };

  /// Where each side's scores and setlists were.
  final Map<SyncSide, Shelves> shelves = {
    for (final s in SyncSide.values) s: Shelves(),
  };

  /// The categories both sides had after their last sync.
  final Set<Object?> sharedCategories = {};

  /// The parts of scores, as they're remembered, that deleting a library or
  /// category that comes back cleared: being in it, and the values in it.
  final Set<String> clearedParts = {};

  /// Where the setlists of such a library are on the side that deleted it,
  /// as it's remembered, by uid.
  final Map<String, String> clearedPlaces = {};

  /// The library a new score is put in where it comes without its own, by
  /// uid: only there, until those come ([keepLibraries]).
  final Map<String, String> lentLibraries = {};

  /// Lines for the status log, in order.
  final List<SyncEvent> log = [];

  SidePlan of(SyncSide side) => side == SyncSide.here ? here : there;

  int get changes => here.changes + there.changes;
}
