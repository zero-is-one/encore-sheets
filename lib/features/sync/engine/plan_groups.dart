part of 'planner.dart';

/// Settling setlists, libraries and blank papers.
extension on Planner {
  void _group(GroupKind kind, String uid) {
    final (a, b) = (groupsOf(here, kind)[uid], groupsOf(there, kind)[uid]);
    if (a != null && b != null) {
      final merged = _together(
        kind,
        _merge(
          _heldGroup(kind, a),
          _heldGroup(kind, b),
          uid: uid,
          lane: (_) => Lane.groups,
        ),
        [a, b],
      );
      for (final (side, own) in [(SyncSide.here, a), (SyncSide.there, b)]) {
        final left = !writable(side) || _left(side, Lane.groups, uid);
        _groupOn(side, kind, uid, own, left ? _heldGroup(kind, own) : merged);
      }
      return;
    }
    final side = a != null ? SyncSide.here : SyncSide.there;
    final own = (a ?? b)!;
    final other = side.other;
    final goneAt = goneOf(_snap(other), kind)[uid];
    final held = _heldGroup(kind, own);
    final alive = latestOf(held.records);
    final fate = _fate(side, alive, goneAt);
    if (goneAt != null && _source == null && alive > millisOf(goneAt)) {
      plan.byClock.add((lane: Lane.groups, uid: uid));
    }
    if (fate.delete case final at?) {
      if (_left(side, Lane.groups, uid)) {
        _groupOn(side, kind, uid, own, held);
        return;
      }
      plan
          .of(side)
          .ops
          .add(DeleteGroup(kind, uid: uid, name: own.name, at: at));
      _log(SyncEventKind.deletingGroup, name: own.name, uid: uid, side: side);
      return;
    }
    // A paper is nothing without its PDF.
    final give =
        fate.give &&
        !(kind == GroupKind.paper && own.pdf == null) &&
        !_left(other, Lane.groups, uid);
    final records = give ? _cameBack(held.records, goneAt) : held.records;
    final now = (items: held.items, records: records);
    _groupOn(side, kind, uid, own, now);
    if (give) _groupOn(other, kind, uid, null, now);
  }

  static Held _heldGroup(GroupKind kind, SideGroup g) =>
      (items: itemsOfGroup(kind, g), records: g.records!);

  /// What [merged] says besides its items one by one. [both]: the group as
  /// each side has it.
  Held _together(GroupKind kind, Held merged, List<SideGroup> both) {
    final (:items, :records) = merged;
    if (kind == GroupKind.paper && lacksFile(items[docItem])) {
      // The PDF comes from the side that has it.
      for (final g in both) {
        final own = itemsOfGroup(kind, g)[docItem];
        if (lacksFile(own)) continue;
        items[docItem] = own;
        records[docItem] = records[docItem]!.replacedBy(fingerprintOf(own), 0);
      }
    }
    if (kind != GroupKind.library) return merged;
    for (final name in records.keys.toList()) {
      if (!name.startsWith(categoryItem) || !records[name]!.gone) continue;
      // A category deleted on one side comes back if the other put
      // something in it since; else what it lists goes with it.
      final values = '$listedItem${name.substring(categoryItem.length)}/';
      final since =
          _source == null &&
          records.entries.any(
            (e) =>
                e.key.startsWith(values) &&
                !e.value.gone &&
                e.value.at > records[name]!.at,
          );
      final had = [for (final g in both) itemsOfGroup(kind, g)[name]]
          .nonNulls
          .firstOrNull;
      if (since && had != null) {
        items[name] = had;
        records[name] = records[name]!.replacedBy(fingerprintOf(had), 0);
        continue;
      }
      final order = '$valuesOrder${name.substring(categoryItem.length)}';
      items.removeWhere((n, _) => n.startsWith(values) || n == order);
      // But not that some were taken out before: it may come back.
      records.removeWhere(
        (n, r) => n.startsWith(values) && !r.gone || n == order,
      );
    }
    _arrangeAgain(items, records, [
      for (final g in both) ?g.records?[categoriesOrder],
    ]);
    return merged;
  }

  /// Puts what [items] have now in their arrangements: something may have
  /// come back, or gone. [known]: arrangements to go by for what came back.
  static void _arrangeAgain(
    Items items,
    Records records, [
    List<ItemRecord> known = const [],
  ]) {
    // The only category there was came back.
    if (known.isNotEmpty && !items.containsKey(categoriesOrder)) {
      final was = known.reduce((a, b) => pick(a, b).record);
      items[categoriesOrder] = was.order ?? const <String>[];
      records[categoriesOrder] = was.copyWith(order: was.order ?? const []);
    }
    for (final name in items.keys.where(isOrder).toList()) {
      final there = arrangedBy(name, items);
      var order = records[name]!.order!;
      if (name == categoriesOrder) {
        for (final r in known) {
          order = arranged(order, r.order ?? const [], {...order, ...there});
        }
      }
      final now = arranged(order, const [], there);
      if (now.isEmpty) {
        items.remove(name);
        records.remove(name);
      } else {
        items[name] = now;
        records[name] = records[name]!.copyWith(order: now);
      }
    }
  }

  /// [side] gets [held] as what it has of [own] (null: nothing yet).
  void _groupOn(
    SyncSide side,
    GroupKind kind,
    String uid,
    SideGroup? own,
    Held held,
  ) {
    final (:items, :records) = kind == GroupKind.setlist
        ? _setlistOn(side, own, held)
        : held;
    if (kind == GroupKind.library) {
      _libraries[side]![uid] = (items: items, records: records);
    }
    if (!writable(side)) return;
    final key = groupKey(kind, uid);
    if (own == null ||
        !sameRecords(own.records!, records) ||
        _rerecorded[side]!.contains(key)) {
      plan.of(side).records[key] = records;
    }
    final before = own == null ? null : _heldGroup(kind, own);
    if (before != null &&
        !(groupsOf(_snap(side.other), kind).containsKey(uid) &&
            _hearsBack(own!.records!, records)) &&
        !_rewritten[side]!.contains(key) &&
        _sameItems(before, (items: items, records: records), (_) => true)) {
      return;
    }
    int latest(bool Function(String name) of) => latestOf({
      for (final e in records.entries)
        if (of(e.key)) e.key: e.value,
    });
    bool folders(String n) =>
        n.startsWith(folderItem) || n.startsWith(placeItem);
    final foldersAt = latest(folders);
    final back = records[existsItem];
    final group = SideGroup(
      uid: uid,
      name: '${items['${fieldItem}name'] ?? ''}',
      at: dateOf(latest((n) => n != existsItem && !folders(n))),
      recovered: back == null || back.gone || kind != GroupKind.setlist
          ? null
          : dateOf(back.at),
      data: composeGroup(
        kind,
        items,
        foldersAt: foldersAt == 0 ? null : dateOf(foldersAt),
      ),
    );
    plan.of(side).ops.add(PutGroup(kind, group, isNew: own == null));
    _log(
      own == null ? SyncEventKind.addingGroup : SyncEventKind.updatingGroup,
      name: group.name,
      uid: uid,
      side: side,
    );
  }

  /// A setlist as it is on [side]: not in a library deleted there, and
  /// without scores that are gone from there for good (unless they're in it
  /// already): it would have a gap for them.
  Held _setlistOn(SyncSide side, SideGroup? own, Held held) {
    final items = {...held.items};
    final records = {...held.records};
    const library = '${fieldItem}library';
    final had = own == null ? const <String, Object?>{} : _setlistItems(own);
    void drop(String name) {
      items.remove(name);
      records.remove(name);
    }

    if (items[library] case final String uid when _libraryGone(side, uid)) {
      drop(library);
    }
    final folder = side == SyncSide.there && thereIsFolder;
    for (final name in items.keys.toList()) {
      if (folder) break;
      if (!name.startsWith(entryItem) || had.containsKey(name)) continue;
      final uid = (items[name]! as Map)['u']! as String;
      if (!_live[side]!.contains(uid) &&
          !_snap(side).trashed.containsKey(uid) &&
          _snap(side).goneScores.containsKey(uid)) {
        drop(name);
      }
    }
    _arrangeAgain(items, records);
    return (items: items, records: records);
  }

  static Items _setlistItems(SideGroup g) => itemsOfGroup(GroupKind.setlist, g);

  /// Whether library [uid] was deleted on [side], and doesn't come back.
  bool _libraryGone(SyncSide side, String uid) =>
      !_libraries[side]!.containsKey(uid) &&
      (_snap(side).goneLibraries.containsKey(uid) ||
          _snap(side).libraries.containsKey(uid));
}

/// Whether [a] and [b] have the same in the items [of] says, with their
/// files where [b] has them.
bool _sameItems(Held a, Held b, bool Function(String name) of) {
  final x = {
    for (final n in a.items.keys)
      if (of(n)) n,
  };
  final y = {
    for (final n in b.items.keys)
      if (of(n)) n,
  };
  return x.length == y.length &&
      x.every((n) {
        if (!y.contains(n)) return false;
        if (isOrder(n)) {
          final (p, q) = (a.items[n]! as List, b.items[n]! as List);
          return p.length == q.length &&
              p.indexed.every((e) => q[e.$1] == e.$2);
        }
        return a.records[n]!.fp == b.records[n]!.fp &&
            lacksFile(a.items[n]) == lacksFile(b.items[n]);
      });
}
