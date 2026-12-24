import '../../../core/models/score_section.dart';
import '../model/pieces.dart';
import '../model/sync_memory.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import 'planner.dart' show comparedSections;

/// What to remember after [plan] was carried out with [options]: [before]
/// (what was remembered), and over it every part that was compared and is
/// now the same on both sides. [here] and [there] are the fingerprints as
/// the two sides have them after the changes.
///
/// A part that still differs (it was left out, skipped, or a change didn't
/// land) keeps what was remembered of it, which is still what both sides
/// came from. One-way syncs, and "only add new", add only what they wrote.
/// Scores and groups that aren't on both sides any more are dropped.
SyncMemory remembered({
  required SyncMemory? before,
  required SyncMemory here,
  required SyncMemory there,
  required SyncOptions options,
  required SyncPlan plan,
}) {
  before = before == null ? null : withoutCleared(before, plan);
  final out = SyncMemory();
  final onlyWritten =
      options.direction != SyncDirection.twoWay ||
      options.rule == MergeRule.onlyNew;
  final ops = [...plan.here.ops, ...plan.there.ops];
  final written = {
    for (final o in ops)
      if (o is PutScore) o.score.uid: o.score.sections.keys.toSet(),
  };
  final writtenGroups = {
    for (final o in ops)
      if (o is PutGroup) SyncMemory.groupPart(o.kind, o.group.uid),
  };
  // Matched only now: what's remembered is about another pair.
  final paired = {
    for (final o in ops)
      if (o is ReUid) o.to,
  };
  final compared = comparedSections(options);
  for (final MapEntry(key: uid, value: a) in here.scores.entries) {
    final b = there.scores[uid];
    if (b == null) continue;
    final old = paired.contains(uid) ? null : before?.scores[uid];
    final next = <String, String?>{...?old};
    for (final section in {
      ...compared,
      // A new score says which libraries it's in also when they aren't
      // synced: a move after that is a change.
      if (written[uid]?.contains(ScoreSection.groups) ?? false)
        ScoreSection.groups,
    }) {
      if (onlyWritten && !(written[uid]?.contains(section) ?? false)) continue;
      if (section == ScoreSection.annotations) {
        _rememberInk(next, old, a, b);
        continue;
      }
      for (final name in {
        SyncMemory.partName(section, options.audio),
        // The same with its file is the same without.
        if (section == ScoreSection.audio) SyncMemory.audioSettings,
      }) {
        final key = a[name];
        if (key != null && key == b[name]) next[name] = key;
        if (SyncMemory.trackParts[name] case final parts?) {
          next
            ..removeWhere((name, _) => name.startsWith('$parts/'))
            ..addAll(rememberedParts(parts, next[name], [a, b, old]));
        }
      }
      next
        ..removeWhere((name, _) => name.startsWith('${section.name}/'))
        ..addAll(rememberedPieces(section.name, old: old, a: a, b: b));
      if (section == ScoreSection.details) {
        const parts = SyncMemory.markParts;
        final whole = next['${section.name}/marks'];
        next
          ..removeWhere((name, _) => name.startsWith('$parts/'))
          ..addAll(rememberedParts(parts, whole, [a, b, old]));
      }
    }
    // As if the other side had taken it out: it goes once the score's own
    // library is there, and is never sent back. (Not when it came out of the
    // Trash into the libraries it was in there.)
    if (plan.lentLibraries[uid] case final library?) {
      final groups = ScoreSection.groups.name;
      final name = '$groups/$library';
      final lent = ops.any(
        (o) =>
            o is PutScore &&
            o.score.uid == uid &&
            switch (o.score.sections[ScoreSection.groups]?.shortKey) {
              null => false,
              final key => key == a[groups] || key == b[groups],
            },
      );
      if (lent && a[name] != b[name]) {
        next[name] = a[name] ?? b[name];
        next.putIfAbsent('$groups/$piecesKnown', () => '');
      }
    }
    if (next.isNotEmpty) out.scores[uid] = next;
  }
  // Without them, one deleted on a side is still to be settled.
  if (!options.groups && before != null) {
    bool on(SyncMemory side, String name) => side.groups.containsKey(name);
    for (final MapEntry(key: name, :value) in before.groups.entries) {
      final whole = SyncMemory.groupOf(name.split('/').take(2).join('/'));
      if (on(here, whole) != on(there, whole)) out.groups[name] = value;
    }
  }
  for (final MapEntry(key: name, value: key) in here.groups.entries) {
    final theirs = there.groups[name];
    // Pieces go with their group.
    if (theirs == null || '/'.allMatches(name).length > 1) continue;
    final settled =
        options.groups &&
        (options.notes || !name.startsWith('${GroupKind.setlist.name}/')) &&
        (!onlyWritten || writtenGroups.contains(SyncMemory.groupOf(name)));
    final value = settled && key == theirs ? key : before?.groups[name];
    if (value != null) out.groups[name] = value;
    if (SyncMemory.isFolders(name)) {
      out.groups.addAll(
        rememberedParts(name, value, [
          here.groups,
          there.groups,
          before?.groups,
        ]).cast(),
      );
    } else if (options.groups &&
        (!onlyWritten || writtenGroups.contains(name))) {
      out.groups.addAll(
        rememberedPieces(
          name,
          old: before?.groups,
          a: here.groups,
          b: there.groups,
        ),
      );
    } else if (before != null) {
      out.groups.addAll({
        for (final e in before.groups.entries)
          if (e.key.startsWith('$name/')) e.key: e.value,
      });
    }
  }
  return out;
}

/// [known] for a side that deleted a library or category [plan] puts back:
/// what that cleared on its scores and setlists isn't a change to them, also
/// when they don't get it back yet (it was left out).
SyncMemory withoutCleared(SyncMemory known, SyncPlan plan) {
  if (plan.clearedParts.isEmpty) return known;
  final scores = {
    for (final MapEntry(key: uid, value: parts) in known.scores.entries)
      uid: {...parts},
  };
  for (final part in plan.clearedParts) {
    final section = part.substring(0, part.indexOf('/'));
    for (final parts in scores.values) {
      if (parts.remove(part) != null) parts.remove(section);
    }
  }
  final groups = {...known.groups};
  for (final MapEntry(key: uid, value: place) in plan.clearedPlaces.entries) {
    final name = SyncMemory.groupPart(GroupKind.setlist, uid);
    if (!groups.containsKey('$name/place')) continue;
    groups
      ..remove(name)
      ..['$name/place'] = place;
  }
  return SyncMemory(scores: scores, groups: groups);
}

/// Puts the annotations of one score in [next], page by page: what [a] and
/// [b] both have, and where they differ what was remembered ([old]), or
/// that it isn't known.
void _rememberInk(
  Map<String, String?> next,
  Map<String, String?>? old,
  Map<String, String?> a,
  Map<String, String?> b,
) {
  const ink = SyncMemory.ink;
  if (!a.containsKey(ink) || !b.containsKey(ink)) return;
  final known = old != null && old.containsKey(ink);
  final names = {
    for (final m in [a, b, if (known) old])
      for (final name in m.keys)
        if (name.startsWith('$ink/')) name,
  };
  next
    ..removeWhere((name, _) => name == ink || name.startsWith('$ink/'))
    ..[ink] = '';
  for (final name in names) {
    final key = a[name] ?? '';
    if (key == (b[name] ?? '')) {
      if (key.isNotEmpty) next[name] = key;
    } else if (!known) {
      next[name] = null;
    } else if (old.containsKey(name)) {
      next[name] = old[name];
    }
  }
}
