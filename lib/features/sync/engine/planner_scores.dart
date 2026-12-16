part of 'planner.dart';

/// Settling scores: parts both sides have, and scores one side lacks.
extension on Planner {
  /// The parts compared, by the options. The PDF always is.
  Set<ScoreSection> get _compared => {
    ScoreSection.document,
    if (options.details) ScoreSection.details,
    if (options.groups) ScoreSection.groups,
    if (options.midi) ScoreSection.midi,
    if (options.annotations) ScoreSection.annotations,
    if (options.audio != AudioMode.ignore) ScoreSection.audio,
  };

  Future<void> _scores() async {
    final uids = {...here.scores.keys, ...there.scores.keys}.toList()
      ..sort((a, b) => _titleOf(a).compareTo(_titleOf(b)));
    for (final uid in uids) {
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
  }

  String _titleOf(String uid) =>
      (here.scores[uid] ?? there.scores[uid])?.title.toLowerCase() ?? '';

  /// [v] as compared: without its audio file when files aren't sent (each
  /// device keeps its own).
  SectionValue? _view(ScoreSection s, SectionValue? v) {
    if (v == null ||
        s != ScoreSection.audio ||
        options.audio != AudioMode.noTransfer ||
        v.data is! Map) {
      return v;
    }
    return SectionValue(
      at: v.at,
      data: {...(v.data! as Map).cast<String, Object?>()}..remove('file'),
    );
  }

  static String _keyOf(SectionValue? v) => v == null || v.isEmpty ? '' : v.key;

  /// Settles each compared part of a score both sides have.
  Future<void> _both(SideScore a, SideScore b) async {
    if (options.rule == MergeRule.onlyNew) return;
    final writes = {SyncSide.here: <ScoreSection, SectionValue>{}};
    writes[SyncSide.there] = {};
    for (final section in _compared) {
      // A score and an item aren't compared page for page.
      if (section == ScoreSection.document && a.isItem != b.isItem) continue;
      final va = _view(section, a.sections[section]);
      final vb = _view(section, b.sections[section]);
      // A part one side lacks counts as empty.
      if (_keyOf(va) == _keyOf(vb)) continue;
      final winner = await _decide(
        MergeQuestion(
          kind: QuestionKind.section,
          uid: a.uid,
          title: a.title,
          section: section,
          here: va,
          there: vb,
          hereAt: va?.at,
          thereAt: vb?.at,
        ),
      );
      if (winner == null || !writable(winner.other)) continue;
      final from = (winner == SyncSide.here ? a : b).sections[section];
      final into = (winner == SyncSide.here ? b : a).sections[section];
      writes[winner.other]![section] = _keepFile(section, from, into);
    }
    for (final MapEntry(key: side, value: parts) in writes.entries) {
      if (parts.isEmpty) continue;
      final target = side == SyncSide.here ? a : b;
      final source = side == SyncSide.here ? b : a;
      final title = parts.containsKey(ScoreSection.details)
          ? source.title
          : target.title;
      plan
          .of(side)
          .ops
          .add(
            PutScore(
              SideScore(
                uid: a.uid,
                title: title,
                parent: source.parent,
                sections: parts,
              ),
              isNew: false,
            ),
          );
      for (final lane in parts.keys.map(laneOf).toSet()) {
        _log(
          SyncEventKind.updating,
          name: title,
          uid: a.uid,
          side: side,
          lane: lane,
        );
      }
    }
  }

  /// The winning [from] as written over [into]: with audio files not sent,
  /// the target keeps its own file. An empty part is written as empty.
  SectionValue _keepFile(
    ScoreSection section,
    SectionValue? from,
    SectionValue? into,
  ) {
    final v = from ?? SectionValue(at: DateTime.now().toUtc(), data: null);
    if (section != ScoreSection.audio ||
        options.audio != AudioMode.noTransfer ||
        v.data is! Map) {
      return v;
    }
    final data = {...(v.data! as Map).cast<String, Object?>()}..remove('file');
    if ((into?.data as Map?)?['file'] case final Object f) data['file'] = f;
    return SectionValue(at: v.at, data: data);
  }

  /// A score only [side] has; the other side deleted it at [goneAt] (null:
  /// it never had it, as far as it knows).
  Future<void> _oneSide(SyncSide side, SideScore x, DateTime? goneAt) async {
    final other = side.other;
    final deleted = goneAt != null && goneAt.isAfter(x.lastEdited);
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
      _trash(side, x, goneAt ?? DateTime.now().toUtc());
    }
  }

  /// Adds [x] to [side], with only the parts the options sync.
  void _add(SyncSide side, SideScore x) {
    final compared = _compared;
    final parts = {
      for (final e in x.sections.entries)
        if (compared.contains(e.key)) e.key: _keepFile(e.key, e.value, null),
    };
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
          ),
        );
    _log(SyncEventKind.adding, name: x.title, uid: x.uid, side: side);
  }

  void _trash(SyncSide side, SideScore x, DateTime at) {
    plan.of(side).ops.add(TrashScore(uid: x.uid, title: x.title, at: at));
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

/// Sync ids of the custom stamps placed in annotation [data].
Set<String> stampIdsIn(Object? data) {
  final out = <String>{};
  void walk(Object? v) {
    switch (v) {
      case final Map<Object?, Object?> m:
        if (m['k'] == 'stamp' && m['t'] is String) {
          final t = m['t']! as String;
          if (t.startsWith(syncStampPrefix)) out.add(t);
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
