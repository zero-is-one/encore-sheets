part of 'library.dart';

/// Detached at flush so edits during a transaction go into the next batch.
/// Sync, restores and bulk reorganizations use reconciliation.
class _Changes {
  bool reconcile = false;
  final scores = <int, Score>{};
  final front = <int>{};
  final trash = <int, TrashedScore>{};
  final erased = <int, TrashedScore>{};
  final lists = <String, Setlist>{};
}

extension _IncrementalStore on LibraryStore {
  Future<void> _saveChanges(_Changes changes, String state) async {
    final was = _saved;
    final moved = <int, double>{};
    for (final id in changes.front) {
      moved[id] = --was.firstKey;
    }
    final deleted = changes.erased.keys.toSet();
    final trashKeys = <int, double>{};
    for (final id in changes.trash.keys) {
      trashKeys[id] = --was.firstTrashKey;
    }
    final puts = <_Put>[
      for (final t in changes.trash.values)
        (t.score, trashKeys[t.score.id]!, t.deletedAt, was.scores[t.score.id]),
      for (final s in changes.scores.values)
        (s, moved[s.id] ?? was.scoreKeys[s.id]!, null, was.scores[s.id]),
    ];
    final retag = puts
        .where((p) => !LibraryStore._sameTags(p.$4, p.$1))
        .toList();
    if (retag.isNotEmpty) {
      await _ensureValues([
        for (final p in retag) ...LibraryStore._valuesOf(p.$1),
      ]);
      await _respellValues(puts, deleted);
    }
    await base.batch((b) {
      for (final ids in _chunks(deleted)) {
        b.deleteWhere(base.scores, (r) => r.id.isIn(ids));
      }
      if (deleted.isNotEmpty) {
        SearchDb.dropScoreSearch(b, deleted);
        b.insertAllOnConflictUpdate(base.tombstones, [
          for (final t in changes.erased.values)
            db.TombstonesCompanion.insert(
              kind: 'scores',
              uid: t.score.uid,
              at: t.deletedAt.toIso8601String(),
            ),
        ]);
      }
      if (puts.isNotEmpty) _putScores(b, puts);
      for (final l in changes.lists.values) {
        final key = was.setlistKeys.putIfAbsent(l.id, () {
          final last = was.setlistOrder.lastOrNull;
          was.setlistOrder.add(l.id);
          return last == null ? 0.0 : was.setlistKeys[last]! + 1;
        });
        _putSetlist(b, l, key, was.setlists[l.id]);
      }
      b.insertAllOnConflictUpdate(base.libraryState, [
        db.LibraryStateCompanion.insert(
          key: LibraryStore._savedKey,
          value: '${DateTime.now().microsecondsSinceEpoch}',
        ),
        if (state != was.state)
          db.LibraryStateCompanion.insert(key: 'state', value: state),
      ]);
    });
    if (retag.isNotEmpty || deleted.isNotEmpty) await _dropUnusedValues();
    if (deleted.isNotEmpty || trashKeys.isNotEmpty) {
      for (final id in [...deleted, ...trashKeys.keys]) {
        was.scores.remove(id);
        was.scoreKeys.remove(id);
      }
      for (final t in changes.erased.values) {
        was.trash.remove(t.score.id);
        was.trashKeys.remove(t.score.id);
        was.stones['scores']![t.score.uid] = t.deletedAt;
      }
      was.trash.addAll(changes.trash);
      was.trashKeys.addAll(trashKeys);
      was.scoreOrder = [];
      was.trashOrder = [];
    }
    was.scores.addAll(changes.scores);
    was.setlists.addAll(changes.lists);
    was.state = state;
    if (moved.isNotEmpty) {
      was.scoreKeys.addAll(moved);
      // Recompute order only on the next structural edit.
      was.scoreOrder = [];
    }
  }

  /// Values are kept once whatever their case and accents, spelled as
  /// first saved. One that [puts] spells anew gets that spelling once no
  /// score has the old one. (Those a category lists are spelled as listed.)
  Future<void> _respellValues(List<_Put> puts, Set<int> gone) async {
    final spelled = <int, (String, String)>{
      for (final (s, _, _, old) in puts)
        if (!LibraryStore._sameTags(old, s))
          for (final (category, name) in LibraryStore._valuesOf(s))
            _values[category]![foldValue(name)]!: (category, name),
    };
    final olds = <(String, String), int>{};
    for (final ids in _chunks(spelled.keys)) {
      for (final r in await (base.select(
        base.categoryValues,
      )..where((r) => r.id.isIn(ids) & r.position.isNull())).get()) {
        if (r.name != spelled[r.id]!.$2) olds[(r.categoryUid, r.name)] = r.id;
      }
    }
    if (olds.isEmpty) return;
    final put = {for (final p in puts) p.$1.id};
    for (final s in [
      for (final p in puts) p.$1,
      for (final s in [
        ..._saved.scores.values,
        for (final t in _saved.trash.values) t.score,
      ])
        if (!put.contains(s.id) && !gone.contains(s.id)) s,
    ]) {
      LibraryStore._valuesOf(s).forEach(olds.remove);
    }
    await base.batch((b) {
      for (final id in olds.values) {
        b.update(
          base.categoryValues,
          db.CategoryValuesCompanion(name: drift.Value(spelled[id]!.$2)),
          where: (r) => r.id.equals(id),
        );
      }
    });
  }

  void _putSetlist(
    drift.Batch b,
    Setlist l,
    double key,
    Setlist? old, {
    DateTime? trashedAt,
  }) {
    // Not a replace: that would delete the setlist's entries too.
    b.insertAllOnConflictUpdate(base.setlists, [
      _setlistRow(l, key, trashedAt),
    ]);
    if (old == null || !_sameOrder(old.scoreIds, l.scoreIds)) {
      b
        ..deleteWhere(base.setlistEntries, (r) => r.setlistId.equals(l.id))
        ..insertAll(base.setlistEntries, [
          for (final (i, id) in l.scoreIds.indexed)
            db.SetlistEntriesCompanion.insert(
              setlistId: l.id,
              position: i,
              scoreId: id,
            ),
        ]);
    }
  }
}
