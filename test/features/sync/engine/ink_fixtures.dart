import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/reader/annotation/layers/annotation_layer.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/planner_options.dart';
import 'package:encore_sheets/features/sync/engine/remember.dart';
import 'package:encore_sheets/features/sync/engine/snapshot_ops.dart';
import 'package:encore_sheets/features/sync/model/ink_parts.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_memory.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';

import 'planner_test.dart' show score, snap, twoWayNewest;

Map<String, Object?> pen(double x, {int layer = 0}) => {
  'k': 'pen',
  'l': layer,
  'p': [x, x],
};

const _ink = ScoreSection.annotations;

/// Score "a" with [ink], marked on day [at].
SideScore marked(
  Map<String, Object?>? ink, {
  int at = 1,
  String pdf = 'p',
  int pdfAt = 1,
  int pages = 2,
}) {
  final s = score(
    'a',
    pdfHash: pdf,
    parts: {_ink: ink},
    times: {_ink: at, ScoreSection.document: pdfAt},
  );
  final doc = s.sections[ScoreSection.document]!;
  return s.copyWith(
    sections: {
      ...s.sections,
      ScoreSection.document: SectionValue(
        at: doc.at,
        data: {...doc.data! as Map<String, Object?>, 'pages': pages},
      ),
    },
  );
}

Future<SyncPlan> plan(
  Snapshot here,
  Snapshot there, {
  SyncMemory? memory,
  PlannerOptions options = twoWayNewest,
}) => Planner(
  here.copy(),
  there.copy(),
  options,
  memory: memory,
  hereName: 'Studio',
  thereName: "Anna's iPad",
  now: DateTime(2026, 12, 16, 12),
).run();

/// The two sides after a sync that made all its changes, with what's
/// remembered of it.
Future<({Snapshot here, Snapshot there, SyncMemory memory, SyncPlan plan})>
sync(
  Snapshot here,
  Snapshot there, {
  SyncMemory? memory,
  PlannerOptions options = twoWayNewest,
}) async {
  final p = await plan(here, there, memory: memory, options: options);
  final (a, b) = (here.copy(), there.copy());
  applyToSnapshot(a, p.here);
  applyToSnapshot(b, p.there);
  return (
    here: a,
    there: b,
    plan: p,
    memory: remembered(
      before: memory,
      here: fingerprintsOf(a),
      there: fingerprintsOf(b),
      options: options,
      plan: p,
    ),
  );
}

Object? inkOf(Snapshot s) => s.scores['a']!.sections[_ink]!.data;
Map<String, List<Object?>> pagesOf(Snapshot s) => inkPagesOf(inkOf(s));
List<Map<String, Object?>> keptOf(Snapshot s) => [
  for (final l in inkLayersOf(inkOf(s)))
    if (AnnotationLayer.isKept(l['id']! as int)) l,
];

/// The marks on page [p], whatever layer they're on.
Set<String> marksOn(Snapshot s, String p) => marksOf(pagesOf(s)[p] ?? const []);

const inkBase = {
  '0': [
    {
      'k': 'pen',
      'l': 0,
      'p': [.1, .1],
    },
  ],
  '1': [
    {
      'k': 'pen',
      'l': 0,
      'p': [.2, .2],
    },
  ],
};

/// What's remembered once both sides had [ink].
Future<SyncMemory> synced([Map<String, Object?>? ink]) async => (await sync(
  snap([marked(ink ?? inkBase)]),
  snap([marked(ink ?? inkBase)]),
)).memory;
