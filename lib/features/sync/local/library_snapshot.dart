import '../../../core/library/library.dart';
import '../../../core/models/setlist.dart';
import '../../import/paper/own_papers.dart';
import '../model/snapshot.dart';
import 'score_sections.dart';

/// Setlist fields kept on each device.
const localSetlistFields = {
  'id',
  'uid',
  'updatedAt',
  'playedAt',
  'scoreIds',
  'placeholders',
  'waiting',
};

/// [lib] as sync sees it, its parts read by [reader]. [onScore] hears of
/// each score read (for progress). With [only], just those scores are in it,
/// and none of the Trash.
Future<Snapshot> snapshotOf(
  Library lib,
  SectionReader reader, {
  void Function(int done, int total)? onScore,
  Set<String>? only,
}) async {
  final snap = Snapshot();
  final scores = only == null
      ? lib.scores
      : [
          for (final s in lib.scores)
            if (only.contains(s.uid)) s,
        ];
  for (final (i, s) in scores.indexed) {
    snap.scores[s.uid] = SideScore(
      uid: s.uid,
      title: s.title,
      parent: s.parent,
      sections: await reader.read(s),
    );
    onScore?.call(i + 1, scores.length);
  }
  if (only == null) {
    for (final t in lib.trash) {
      final s = t.score;
      snap.trashed[s.uid] = SideScore(
        uid: s.uid,
        title: s.title,
        parent: s.parent,
        sections: await reader.read(s),
      );
    }
  }
  for (final e in lib.erasedScores.entries) {
    snap.goneScores[e.key] = e.value.toUtc();
  }
  for (final t in lib.trash) {
    snap.goneScores[t.score.uid] = t.deletedAt.toUtc();
  }
  for (final l in lib.setlists) {
    snap.setlists[l.uid] = setlistGroup(l, lib);
  }
  snap.goneSetlists.addAll({
    for (final e in lib.erasedSetlists.entries) e.key: e.value.toUtc(),
    for (final t in lib.trashedSetlists) t.setlist.uid: t.deletedAt.toUtc(),
  });
  for (final l in lib.libraries) {
    snap.libraries[l.uid] = SideGroup(
      uid: l.uid,
      name: l.name,
      at: (l.updatedAt ?? DateTime.utc(1970)).toUtc(),
      // Categories and setlist folders only when there are some, so a
      // library without any compares as before they existed.
      data: {
        'name': l.name,
        if (l.categories.isNotEmpty)
          'categories': [for (final c in l.categories) c.toJson()],
        if (!l.folders.isEmpty) libraryFoldersKey: l.folders.toJson(),
      },
    );
  }
  snap.goneLibraries.addAll({
    for (final e in lib.deletedLibraries.entries) e.key: e.value.toUtc(),
  });
  final papers = reader.docs.read(OwnPapers.doc) ?? const {};
  for (final p in OwnPapers.papersIn(papers)) {
    final pdf = await reader.files(p.file);
    snap.papers[p.uid] = SideGroup(
      uid: p.uid,
      name: p.name,
      at: p.updatedAt,
      data: {
        'name': p.name,
        'added': p.addedAt.toIso8601String(),
        'pages': p.pages,
        if (pdf != null) 'pdf': pdf.toJson(),
      },
    );
  }
  snap.gonePapers.addAll(OwnPapers.goneIn(papers));
  snap.coming.addAll(reader.coming);
  snap.stamps.addAll(reader.stamps.used);
  snap.layers.addAll(reader.sharedLayers);
  return snap;
}

/// Setlist [l] as sync sees it: its fields and its running order, scores
/// by uid (a slot waiting for a score counts as that score).
SideGroup setlistGroup(Setlist l, Library lib) {
  final entries = [
    for (final (i, e) in l.runningOrder.indexed)
      if (e.scoreId case final id?)
        // One it no longer knows takes no place in it.
        ?switch (lib.tryById(id)) {
          final s? => {'u': s.uid, 't': s.title},
          null => null,
        }
      else if (l.waiting[i] case final uid?)
        {'u': uid, 't': e.slot!.note}
      else
        {'n': e.slot!.note},
  ];
  return SideGroup(
    uid: l.uid,
    name: l.name,
    at: (l.updatedAt ?? l.addedAt ?? DateTime.utc(1970)).toUtc(),
    recovered: lib.recoveredSetlists[l.uid]?.toUtc(),
    data: {
      for (final e in l.toJson().entries)
        if (!localSetlistFields.contains(e.key)) e.key: e.value,
      'entries': entries,
    },
  );
}
