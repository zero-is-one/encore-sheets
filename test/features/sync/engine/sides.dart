import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/reader/annotation/layers/annotation_layer.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/records.dart';
import 'package:encore_sheets/features/sync/engine/snapshot_ops.dart';
import 'package:encore_sheets/features/sync/model/ink_parts.dart';
import 'package:encore_sheets/features/sync/model/item_record.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';

DateTime t(int day) => DateTime.utc(2026, 12, day);

FileRef pdf(String h) => FileRef(hash: h, size: h.length);

/// Score [uid], all of it from day [at] but for what [times] says.
SideScore score(
  String uid, {
  String title = 'Piece',
  int at = 1,
  String pdfHash = 'p',
  int pages = 2,
  List<String>? ids,
  Map<ScoreSection, Object?> parts = const {},
  Map<ScoreSection, int> times = const {},
  String parent = '',
  int from = 0,
  int? to,
}) => SideScore(
  uid: uid,
  title: title,
  parent: parent,
  sections: {
    ScoreSection.document: SectionValue(
      at: t(times[ScoreSection.document] ?? at),
      data: parent.isEmpty
          ? {'pages': pages, 'pdf': pdf(pdfHash).toJson(), 'ids': ?ids}
          : {
              'pages': (to ?? from) - from + 1,
              'item': {'parent': parent, 'from': from, 'to': to ?? from},
            },
    ),
    for (final s in ScoreSection.values)
      if (s != ScoreSection.document && s != ScoreSection.display)
        s: SectionValue(
          at: t(times[s] ?? at),
          data: parts.containsKey(s)
              ? parts[s]
              : s == ScoreSection.details
              ? {'title': title}
              : null,
        ),
  },
);

Snapshot snap(List<SideScore> scores, {Map<String, DateTime>? gone}) =>
    Snapshot(scores: {for (final s in scores) s.uid: s}, goneScores: gone);

SyncPlan plan(
  Snapshot here,
  Snapshot there, {
  SyncOptions options = const SyncOptions(),
  Set<LeftOut> leftOut = const {},
  bool folder = false,
}) => Planner(
  here.copy(),
  there.copy(),
  options,
  hereName: 'Studio',
  thereName: "Anna's iPad",
  thereIsFolder: folder,
  leftOut: leftOut,
  now: DateTime(2026, 12, 16, 12),
).run();

typedef Synced = ({Snapshot here, Snapshot there, SyncPlan plan});

/// The two sides after a sync that made all its changes.
Synced sync(
  Snapshot here,
  Snapshot there, {
  SyncOptions options = const SyncOptions(),
  Set<LeftOut> leftOut = const {},
  bool folder = false,
}) {
  final (a, b) = (here.copy(), there.copy());
  dateSnapshot(a);
  dateSnapshot(b);
  final p = plan(a, b, options: options, leftOut: leftOut, folder: folder);
  applyToSnapshot(a, p.here);
  applyToSnapshot(b, p.there);
  return (here: a, there: b, plan: p);
}

/// Both sides once they synced [s].
Synced both(Snapshot s) => sync(s, s);

/// [now], as a device has it whose library was [was] before its user
/// changed it.
Snapshot edited(Snapshot was, Snapshot now) {
  final rows = <String, Map<String, Object?>>{
    for (final s in was.scores.values)
      scoreKey(s.uid): recordsToJson(s.records!),
    for (final kind in GroupKind.values)
      for (final g in groupsOf(was, kind).values)
        groupKey(kind, g.uid): recordsToJson(g.records!),
  };
  final out = now.copy();
  dateSnapshot(out, rows: rows);
  return out;
}

Map<String, Object?> pen(double x, {int layer = 0}) => {
  'k': 'pen',
  'l': layer,
  'p': [x, x],
};

const _ink = ScoreSection.annotations;

/// A library of score "a" alone with [ink], marked on day [at].
Snapshot marked(
  Map<String, Object?>? ink, {
  int at = 1,
  String pdf = 'p',
  int pdfAt = 1,
  int pages = 2,
  List<String>? ids,
}) => snap([
  score(
    'a',
    pdfHash: pdf,
    pages: pages,
    ids: ids,
    parts: {_ink: ink},
    times: {_ink: at, ScoreSection.document: pdfAt},
  ),
]);

Object? inkOf(Snapshot s, [String uid = 'a']) =>
    s.scores[uid]!.sections[_ink]!.data;
Map<String, List<Object?>> pagesOf(Snapshot s, [String uid = 'a']) =>
    inkPagesOf(inkOf(s, uid));
List<Map<String, Object?>> keptOf(Snapshot s, [String uid = 'a']) => [
  for (final l in inkLayersOf(inkOf(s, uid)))
    if (AnnotationLayer.isKept(l['id']! as int)) l,
];

/// The marks on page [p], whatever layer they're on.
Set<String> marksOn(Snapshot s, String p) => marksOf(pagesOf(s)[p] ?? const []);

Map<Object?, Object?> detailsOf(Snapshot s, [String uid = 'a']) =>
    s.scores[uid]!.sections[ScoreSection.details]!.data! as Map;
