import '../../../core/models/score_section.dart';
import 'item_record.dart';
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

/// A change the user left out: what [side] would get in [lane] for the
/// score, setlist, library or paper [uid].
typedef LeftOut = ({SyncSide side, Lane lane, String uid});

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
        relaid: {
          for (final s in (j['relaid'] as List?) ?? const [])
            ?ScoreSection.values.asNameMap()[s],
        },
        order: (j['order'] as List?)?.cast(),
        keepsTrack: j['keepsTrack'] == true,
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
  const PutScore(
    this.score, {
    required this.isNew,
    this.relaid = const {},
    this.order,
    this.keepsTrack = false,
  });

  final SideScore score;
  final bool isNew;

  /// The parts that only change because the pages do: what's in them is
  /// what that side had, on the same music.
  final Set<ScoreSection> relaid;

  /// If its pages change: for each new one, the page (0-based) it was, or
  /// null for one that side didn't have.
  final List<int?>? order;

  /// The recording it gets was put on without knowing of the one that side
  /// has: that one stays on the score too.
  final bool keepsTrack;

  Set<ScoreSection> get sections => score.sections.keys.toSet();

  /// Whether it only follows the pages of the book the score is from.
  bool get onlyRelaid => !isNew && relaid.containsAll(sections);

  @override
  Map<String, Object?> toJson() => {
    'op': 'put',
    'uid': score.uid,
    'new': isNew,
    if (relaid.isNotEmpty) 'relaid': [for (final s in relaid) s.name],
    'order': ?order,
    if (keepsTrack) 'keepsTrack': true,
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
    ..records.addAll({
      for (final e in ((j['records'] as Map?) ?? const {}).entries)
        e.key as String: ?recordsFromJson(e.value),
    })
    ..deleted.addAll({
      for (final e in ((j['deleted'] as Map?) ?? const {}).entries)
        e.key as String: ?DateTime.tryParse('${e.value}')?.toUtc(),
    });

  final List<SyncOp> ops = [];

  /// Files this side needs to receive, by hash.
  final Map<String, FileRef> files = {};

  /// Custom stamps (by sync id) the annotations it gets use.
  final Map<String, Map<String, Object?>> stamps = {};

  /// Names of the shared layers (by id, top first) the annotations it gets
  /// are on, for those it doesn't have.
  final Map<String, String> layers = {};

  /// The records it has after this, of all that has others than before (by
  /// `scoreKey` or `groupKey`).
  final Map<String, Records> records = {};

  /// When pieces (by uid) it only has as deleted with their book were
  /// deleted by themselves: no change the user sees.
  final Map<String, DateTime> deleted = {};

  bool get isEmpty => ops.isEmpty;

  /// The scores its changes touch; null when that can't be told one by one
  /// (a score's uid changes, and others name it).
  Set<String>? get touched => ops.any((o) => o is ReUid)
      ? null
      : {
          for (final o in ops)
            if (o is PutScore) o.score.uid else if (o is TrashScore) o.uid,
        };

  /// How many changes the sync screen counts: one per score, setlist,
  /// library or paper touched.
  int get changes =>
      ops.where((o) => o is! ReUid && !(o is PutScore && o.onlyRelaid)).length;

  /// What's in each lane, for the sync screen.
  Map<Lane, List<LaneItem>> get lanes {
    final out = {for (final l in Lane.values) l: <LaneItem>[]};
    for (final op in ops) {
      switch (op) {
        case PutScore(isNew: true, :final score):
          out[Lane.newScores]!.add((uid: score.uid, title: score.title));
        case PutScore(:final score, :final relaid):
          for (final s in {
            for (final s in score.sections.keys)
              if (!relaid.contains(s)) laneOf(s),
          }) {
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
    'records': {for (final e in records.entries) e.key: recordsToJson(e.value)},
    if (deleted.isNotEmpty)
      'deleted': {
        for (final e in deleted.entries) e.key: e.value.toIso8601String(),
      },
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

/// What a sync will do to each side.
class SyncPlan {
  final SidePlan here = SidePlan();
  final SidePlan there = SidePlan();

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

  /// Lines for the status log, in order.
  final List<SyncEvent> log = [];

  SidePlan of(SyncSide side) => side == SyncSide.here ? here : there;

  int get changes => here.changes + there.changes;
}
