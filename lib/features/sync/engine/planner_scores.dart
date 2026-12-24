part of 'planner.dart';

/// The parts of a score compared with [options], the PDF (which always is)
/// first.
Set<ScoreSection> comparedSections(SyncOptions options) => {
  ScoreSection.document,
  if (options.details) ScoreSection.details,
  if (options.groups) ScoreSection.groups,
  if (options.midi) ScoreSection.midi,
  if (options.annotations) ScoreSection.annotations,
  if (options.audio != AudioMode.ignore) ScoreSection.audio,
};

/// Settling scores: those both sides have ([_both]), and those one side
/// lacks.
extension on Planner {
  Future<void> _scores() async {
    final uids = {...here.scores.keys, ...there.scores.keys}.toList()
      ..sort((a, b) => _titleOf(a).compareTo(_titleOf(b)));
    // Books first: their pieces go by the pages the book gets.
    bool piece(String uid) => (here.scores[uid] ?? there.scores[uid])!.isItem;
    for (final uid in [
      for (final uid in uids)
        if (!piece(uid)) uid,
      ...uids.where(piece),
    ]) {
      final a = here.scores[uid];
      final b = there.scores[uid];
      _log(SyncEventKind.comparing, name: (a ?? b)!.title);
      if (a != null && b != null) {
        await _both(a, b);
      } else if (a != null) {
        await _oneSide(SyncSide.here, a, there.goneScores[uid]);
      } else {
        await _oneSide(SyncSide.there, b!, here.goneScores[uid]);
      }
    }
    _holdPages();
    // Listed by title all the same.
    final place = {for (final (i, uid) in uids.indexed) uid: i};
    int placeOf(SyncOp o) => switch (o) {
      PutScore(:final score) => place[score.uid]!,
      TrashScore(:final uid) => place[uid]!,
      _ => -1,
    };
    for (final side in SyncSide.values) {
      mergeSort(
        plan.of(side).ops,
        compare: (a, b) => placeOf(a).compareTo(placeOf(b)),
      );
    }
  }

  String _titleOf(String uid) =>
      (here.scores[uid] ?? there.scores[uid])?.title.toLowerCase() ?? '';

  /// A score only [side] has; the other side deleted it at [goneAt] (null:
  /// it never had it, as far as it knows).
  Future<void> _oneSide(SyncSide side, SideScore x, DateTime? goneAt) async {
    final other = side.other;
    // Unchanged since the last sync, the deletion is what's new; unless it
    // was recovered after that.
    final back = x.sections[ScoreSection.display]?.at;
    final untouched =
        goneAt != null &&
        options.rule == MergeRule.newest &&
        !(back?.isAfter(goneAt) ?? false) &&
        _untouched(x);
    // Its page went with it from the pages both sides get. What was changed
    // of it since goes to the Trash too.
    final book = _moved[x.parent];
    final lostPage =
        goneAt != null &&
        options.rule == MergeRule.newest &&
        book != null &&
        !book.held &&
        book.from == other;
    if (lostPage) _lostPages.add(x.uid);
    final deleted =
        goneAt != null &&
        (untouched || lostPage || goneAt.isAfter(x.lastEdited));
    if (goneAt != null &&
        options.rule == MergeRule.newest &&
        !untouched &&
        !lostPage) {
      plan.byClock.add((lane: Lane.trash, uid: x.uid));
    }
    // true: give it to the other side; false: delete it here; null: skip.
    bool? keep;
    if (options.rule.asks && (options.rule == MergeRule.ask || deleted)) {
      final pick = await _decide(
        MergeQuestion(
          kind: deleted ? QuestionKind.deleted : QuestionKind.onlyOne,
          uid: x.uid,
          title: x.title,
          here: side == SyncSide.here ? x : null,
          there: side == SyncSide.there ? x : null,
          hereAt: side == SyncSide.here ? x.lastEdited : goneAt,
          thereAt: side == SyncSide.there ? x.lastEdited : goneAt,
          onlyOn: side,
        ),
      );
      keep = pick == null ? null : pick == side;
    } else if (options.rule.asks || options.rule == MergeRule.onlyNew) {
      // New items are added; a deletion is left alone.
      keep = deleted ? null : true;
    } else if (deleted) {
      final winner = switch (options.rule) {
        MergeRule.alwaysThis => SyncSide.here,
        MergeRule.alwaysOther => SyncSide.there,
        _ => other,
      };
      keep = winner == side;
    } else {
      keep = writable(other) ? true : false;
    }
    if (keep == true && writable(other) && SyncRules.adds(options)) {
      _add(other, x);
    } else if (keep == false &&
        writable(side) &&
        (options.rule.asks || SyncRules.deletes(options))) {
      _trash(
        side,
        x,
        goneAt == null
            ? now.toUtc()
            : untouched || lostPage
            ? _after(goneAt, x.lastEdited)
            : goneAt,
      );
    }
  }

  /// Whether every part of [x] is as it was after the last sync.
  bool _untouched(SideScore x) {
    for (final MapEntry(key: section, value: v) in x.sections.entries) {
      switch (section) {
        case ScoreSection.display:
          break;
        case ScoreSection.annotations:
          if (_paired.contains(x.uid)) return false;
          final old = memory?.scores[x.uid];
          if (old == null || !old.containsKey(SyncMemory.ink)) return false;
          final was = _inkWas(x.uid);
          final keys = {
            ...v.inkKeys.keys,
            for (final name in old.keys)
              if (name.startsWith('${SyncMemory.ink}/'))
                name.substring(SyncMemory.ink.length + 1),
          };
          if (keys.any((k) => was(k) != (v.inkKeys[k] ?? ''))) return false;
        case ScoreSection.details:
          if (_paired.contains(x.uid) ||
              !piecesUntouched(
                memory?.scores[x.uid],
                section.name,
                v.shortKey,
                sectionPiecesOf(section, v),
              )) {
            return false;
          }
        default:
          if (_was(x.uid, section.name) != v.shortKey) return false;
      }
    }
    return memory != null;
  }

  /// Whether what was deleted at [goneAt] (null: it wasn't) and brought back
  /// with parts as old as [edited] goes to the Trash again with the next
  /// device that hears of the deletion.
  bool _staysGone(DateTime? goneAt, DateTime edited) =>
      goneAt != null && !edited.isAfter(goneAt);

  /// The date of a recovery made by this sync of what was deleted at
  /// [goneAt]: after that, also when a clock is ahead.
  DateTime _recoveredNow(DateTime goneAt) {
    final at = _after(goneAt, null);
    return now.isAfter(at) ? now.toUtc() : at;
  }

  /// Adds [x] to [side], with only the parts the options sync, and the
  /// libraries it's in: it has to be in one there ([keepLibraries]).
  void _add(SyncSide side, SideScore x) {
    final compared = {...comparedSections(options), ScoreSection.display};
    final goneAt = _snap(side).goneScores[x.uid];
    final parts = {
      for (final e in x.sections.entries)
        if (compared.contains(e.key))
          e.key: _signed(side, e.key, _keepFile(e.key, e.value, null)),
    };
    const groups = ScoreSection.groups;
    if (x.sections[groups] case final v? when !options.groups) {
      // As good as never set there: any other is the later.
      parts[groups] = SectionValue(at: DateTime.utc(1970), data: v.data);
    }
    if (_staysGone(goneAt, x.copyWith(sections: parts).lastEdited)) {
      parts[ScoreSection.display] = SectionValue(
        at: _recoveredNow(goneAt!),
        data: null,
      );
    }
    plan
        .of(side)
        .ops
        .add(
          PutScore(
            SideScore(
              uid: x.uid,
              title: x.title,
              parent: x.parent,
              sections: parts,
            ),
            isNew: true,
            keepsNewer: options.rule == MergeRule.newest,
          ),
        );
    _log(SyncEventKind.adding, name: x.title, uid: x.uid, side: side);
  }

  void _trash(SyncSide side, SideScore x, DateTime at) {
    plan
        .of(side)
        .ops
        .add(TrashScore(uid: x.uid, title: x.title, at: at, parent: x.parent));
    _log(SyncEventKind.trashing, name: x.title, uid: x.uid, side: side);
  }

  /// Items bring their parent along; a parent items still use isn't
  /// deleted.
  void _parents() {
    for (final side in SyncSide.values) {
      final p = plan.of(side);
      final snap = _snap(side);
      final source = _snap(side.other);
      Set<String> live() =>
          {
            ...snap.scores.keys,
            for (final o in p.ops)
              if (o is PutScore) o.score.uid,
          }..removeAll([
            for (final o in p.ops)
              if (o is TrashScore) o.uid,
          ]);
      var added = true;
      while (added) {
        added = false;
        final have = live();
        for (final o in [...p.ops]) {
          if (o is! PutScore || !o.isNew || !o.score.isItem) continue;
          final parent = o.score.parent;
          if (have.contains(parent)) continue;
          final s = source.scores[parent];
          if (s == null) continue;
          _add(side, s);
          added = true;
          break;
        }
      }
      final put = {
        for (final o in p.ops)
          if (o is PutScore) o.score.uid: o.score,
      };
      final usedAsParent = <String>{};
      for (final uid in live()) {
        final s = snap.scores[uid] ?? put[uid];
        if (s != null && s.isItem) usedAsParent.add(s.parent);
      }
      p.ops.removeWhere((o) {
        if (o is! TrashScore || !usedAsParent.contains(o.uid)) return false;
        _log(SyncEventKind.keptParent, name: o.title, side: side);
        return true;
      });
    }
  }

  /// The files, custom stamps and shared layers each side needs for what
  /// it gets.
  void _filesAndStamps() {
    for (final side in SyncSide.values) {
      final p = plan.of(side);
      final has = _snap(side).files;
      final source = _snap(side.other);
      final layers = <String>{};
      for (final o in p.ops) {
        if (o case PutGroup(kind: GroupKind.paper, :final group)) {
          if (group.pdf case final f? when !has.containsKey(f.hash)) {
            p.files[f.hash] = f;
          }
        }
        if (o is! PutScore) continue;
        for (final f in [
          o.score.pdf,
          if (options.audio == AudioMode.transfer) o.score.audio,
        ]) {
          if (f != null && !has.containsKey(f.hash)) p.files[f.hash] = f;
        }
        final ink = o.score.sections[ScoreSection.annotations]?.data;
        for (final id in stampIdsIn(ink)) {
          if (source.stamps[id] case final s?) p.stamps[id] = s;
        }
        layers.addAll(sharedLayerIdsIn(ink));
      }
      p.layers.addAll({
        for (final e in source.layers.entries)
          if (layers.contains(e.key)) e.key: e.value,
      });
    }
  }
}

/// Sync ids of the custom stamps and pictures placed in annotation [data].
Set<String> stampIdsIn(Object? data) {
  final out = <String>{};
  void walk(Object? v) {
    switch (v) {
      case final Map<Object?, Object?> m:
        if (m['k'] == 'stamp' && m['t'] is String) {
          final t = m['t']! as String;
          if (t.startsWith(syncStampPrefix) ||
              t.startsWith(carriedImagePrefix)) {
            out.add(t);
          }
        }
        m.values.forEach(walk);
      case final List<Object?> l:
        l.forEach(walk);
    }
  }

  walk(data);
  return out;
}

/// Ids of the layers the ink in annotation [data] is on that aren't the
/// score's own.
Set<String> sharedLayerIdsIn(Object? data) {
  if (data is! Map) return {};
  return {
    for (final MapEntry(:key, :value) in data.entries)
      if (int.tryParse('$key') != null && value is List)
        for (final i in value)
          if (i is Map) '${i['l'] ?? 0}',
  }..removeAll([
    for (final l in (data['layers'] as List?) ?? const [])
      if (l is Map) '${l['id']}',
  ]);
}

/// How annotations sent between devices name a custom stamp: by its
/// content, so the same stamp has the same name everywhere.
const syncStampPrefix = 'cs-';
