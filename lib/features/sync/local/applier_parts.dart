part of 'applier.dart';

/// Writing each part of a score.
extension on LocalApplier {
  /// Puts [op]'s score in the library. False when a new score can't be
  /// added (its PDF, or a piece's book, isn't available).
  Future<bool> _putScore(_ScorePuts puts, PutScore op, SidePlan plan) async {
    final incoming = op.score;
    var parts = {...incoming.sections};
    final existing = puts.byUid(incoming.uid);
    // Put in after all else ([_putTrack]).
    parts.remove(ScoreSection.audio);
    if (parts.isEmpty) return false;
    if (existing == null &&
        !(_canShow(parts[ScoreSection.document]) &&
            (!incoming.isItem || puts.byUid(incoming.parent) != null))) {
      onEvent?.call(SyncEvent(SyncEventKind.noPdf, name: incoming.title));
      return false;
    }
    var s =
        existing ??
        Score(
          id: _newIds.isEmpty ? puts.lib.reserveScoreId() : _newIds.removeAt(0),
          title: incoming.title,
          uid: incoming.uid,
          addedAt: DateTime.now(),
        );
    // The pages first: what's on them stays out if they do.
    const document = ScoreSection.document;
    if (parts[document] case final v?) {
      s = (await _document(s, v)).stamped([document], v.at.toLocal());
    }
    if (existing != null && op.order != null) _follow(existing, op.order!);
    parts = _onOwnLayers(s, parts, plan, order: op.order);
    for (final MapEntry(key: section, value: v) in parts.entries) {
      if (section == document) continue;
      s = switch (section) {
        ScoreSection.details => _details(s, v),
        ScoreSection.groups => s.copyWith(
          libraries: [
            ...?((v.data as Map?)?['libraries'] as List?)?.cast<String>(),
          ],
        ),
        ScoreSection.midi => _midi(s, v),
        ScoreSection.annotations => _annotations(s, v, plan),
        // Display: only a date. The others aren't put in here.
        ScoreSection.display || ScoreSection.audio || document => s,
      }.stamped([section], v.at.toLocal());
    }
    // The details bring the zooms as they were.
    if (existing != null && op.order != null) _followZooms(s.id, op.order!);
    if (existing == null) {
      // The parts it came without are as good as never set here: the first
      // sync that takes them in must not find them newer.
      s = s.copyWith(title: incoming.title).stamped([
        for (final section in ScoreSection.values)
          if (!parts.containsKey(section)) section,
      ], DateTime.utc(1970));
    }
    puts.put(s, was: existing, sections: parts.keys.toSet());
    return true;
  }

  /// Keeps [s] in the Trash as an earlier version when [doc] brings
  /// another PDF for it (its pages were changed on another device), before
  /// any of its parts are replaced. Pending until that PDF is there
  /// ([_kept]).
  Future<void> _keepVersion(Score s, SectionValue? doc) async {
    final pdf = FileRef.inData(doc?.data, 'pdf');
    if (pdf == null || s.isItem || _source(pdf.hash) == null) return;
    final rel = _ownFile(s);
    if (rel == null || !AppStorage.file(rel).existsSync()) return;
    if ((await fingerprints.of(rel))?.hash == pdf.hash) return;
    _kept[s.id] = await keepEarlierVersion(s, pending: true);
    PdfSources.shared.replaced(s.uid, null);
  }

  /// The library file with [s]'s PDF: one a restore couldn't put in place
  /// (on Windows, while it was open) has another name.
  String? _ownFile(Score s) => switch (s.file) {
    final f? when !s.isItem && f.startsWith('scores/') => f,
    _ => null,
  };

  /// A new score can be shown: it's an item, a bundled asset, or its PDF
  /// is here.
  bool _canShow(SectionValue? doc) {
    final d = doc?.data;
    if (d is! Map) return false;
    if (d['item'] != null || d['asset'] != null) return true;
    final pdf = FileRef.inData(d, 'pdf');
    return pdf != null && _source(pdf.hash) != null;
  }

  /// Has what only this device has of [s] follow its pages, now arranged as
  /// [order] says ([PutScore.order]): the page turns of its other
  /// recordings, and pieces of it in the Trash.
  void _follow(Score s, List<int?> order) => SectionStamper.quietlySync(() {
    _moved[s.id] = order;
    PracticeCues.remapPages(s.id, order);
    if (!s.isItem) moveTrashedPieces(s, order);
  });

  /// As [_follow], for the page zooms of score [id].
  void _followZooms(int id, List<int?> order) {
    final marks = AppStorage.read('marks/$id');
    if (marks == null || !ownMarks.any((k) => marks[k] is Map)) return;
    SectionStamper.writeSynced('marks/$id', {
      ...marks,
      for (final k in ownMarks)
        if (marks[k] case final Map<Object?, Object?> zooms)
          k: {
            for (final (i, was) in order.indexed)
              if (was != null) '$i': ?zooms['$was'],
          },
    });
  }

  /// [s] with document [v].
  Future<Score> _document(Score s, SectionValue v) async {
    final d = ((v.data as Map?) ?? const {}).cast<String, Object?>();
    var out = s.copyWith(pages: d['pages'] as int? ?? s.pages);
    if (d['item'] case final Map<Object?, Object?> item) {
      out = out.copyWith(
        parent: item['parent'] as String? ?? '',
        from: item['from'] as int? ?? 0,
        to: item['to'] as int? ?? 0,
      );
    } else if (d['asset'] case final String asset) {
      out = out.copyWith(file: asset);
    } else if (FileRef.inData(d, 'pdf') case final pdf?) {
      final rel = _ownFile(s) ?? 'scores/${s.id}.pdf';
      if (await _place(pdf, rel)) {
        if (_kept.remove(s.id) case final v?) {
          EarlierVersions.shared.written(v);
        }
        out = out.copyWith(file: rel);
        _keepPageIds(s.id, d['ids']);
        Library.bumpRevision(s.id);
      }
    } else if (_ownFile(s) == null) {
      _keepPageIds(s.id, d['ids']);
    }
    return out;
  }

  /// Keeps the [ids] sent for the pages of score [id] (null: those its PDF
  /// comes with).
  void _keepPageIds(int id, Object? ids) {
    if (ids == null && AppStorage.read('pages/$id') == null) return;
    PageIds.save(id, (ids as List?)?.cast());
  }

  /// Puts the file [ref] at library path [rel]. False when it isn't
  /// available. Throws [SyncConflict] when it's to come from a file of this
  /// library that was edited since the sync read it.
  Future<bool> _place(FileRef ref, String rel) async {
    final target = AppStorage.file(rel);
    if (target.existsSync() && (await fingerprints.of(rel))?.hash == ref.hash) {
      return true;
    }
    final source = _source(ref.hash);
    if (source == null) return false;
    await target.parent.create(recursive: true);
    final tmp = File('${target.path}.sync');
    Library.filesReplacing?.call();
    // What was received was checked as it arrived.
    final checked = Staging.has(source);
    await _bring(source, tmp, once: _needed[ref.hash] == 1);
    if (!checked && await hashFile(tmp) != ref.hash) {
      await tmp.delete();
      throw const SyncConflict(edited: true);
    }
    await _setAside(rel, target);
    if (target.existsSync()) await _deleteOpen(target);
    await tmp.rename(target.path);
    forgetReplaced(target);
    fingerprints.record(rel, ref.hash);
    return true;
  }

  /// Puts [source] at [to]. A received file that goes to one place ([once])
  /// is moved: copying a library of them would hold the user up.
  static Future<void> _bring(File source, File to, {required bool once}) async {
    if (once && Staging.has(source)) {
      try {
        await source.rename(to.path);
        return;
      } on FileSystemException {
        // On another volume.
      }
    }
    await source.copy(to.path);
  }

  /// Deletes [target], which may be the PDF in the reader: Windows doesn't
  /// delete a file that's open, so the reader lets go of it then, until
  /// [_refresh], and if that's not enough the score windows close.
  Future<void> _deleteOpen(File target) async {
    for (var tries = 0; ; tries++) {
      try {
        await target.delete();
        return;
      } on FileSystemException catch (e) {
        // ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION.
        if (tries == 40 || !const {32, 33}.contains(e.osError?.errorCode)) {
          rethrow;
        }
        // Still open: a score window has it, and opens its PDFs itself.
        if (tries == 20) await Backups.beforeReplacing?.call();
        if (_reopen == null) {
          _reopen = OpenDocuments.close();
          PageTextIndex.performing(this, true);
        }
        // Closing takes a moment.
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  }

  /// How often [plan] puts each file somewhere, by hash: also the ones it
  /// lists no transfer for, as the library has them.
  Map<String, int> _filesIn(SidePlan plan) {
    final out = <String, int>{};
    for (final hash in [
      for (final op in plan.ops) ...[
        if (op is PutScore) ...[
          ?FileRef.inData(
            op.score.sections[ScoreSection.document]?.data,
            'pdf',
          )?.hash,
          ?FileRef.inData(
            op.score.sections[ScoreSection.audio]?.data,
            'file',
          )?.hash,
        ],
        if (op is PutGroup) ?op.group.pdf?.hash,
      ],
    ]) {
      out[hash] = (out[hash] ?? 0) + 1;
    }
    return out;
  }

  /// The file with [hash]: one this sync replaced, received or here.
  File? _source(String hash) => _aside[hash] ?? files(hash);

  /// Keeps a copy of [target] (library path [rel]), about to be replaced,
  /// when another change of this sync needs what it holds.
  Future<void> _setAside(String rel, File target) async {
    final was = (await fingerprints.of(rel))?.hash;
    if (was == null || !_needed.containsKey(was) || _aside.containsKey(was)) {
      return;
    }
    final dir = _asideDir ??= await Directory.systemTemp.createTemp(
      'encore-sync-aside-',
    );
    _aside[was] = await target.copy('${dir.path}/$was');
  }

  /// Puts blank paper [g] in the library. False when its PDF isn't
  /// available.
  Future<bool> _putPaper(SideGroup g) async {
    final pdf = g.pdf;
    if (pdf == null || !await _place(pdf, OwnPaper.fileOf(g.uid))) {
      onEvent?.call(SyncEvent(SyncEventKind.noPdf, name: g.name));
      return false;
    }
    final paper = OwnPaper.fromJson({
      ...g.data,
      'uid': g.uid,
      'name': g.name,
      'updated': g.at.toIso8601String(),
    });
    if (paper != null) OwnPapers.shared.put(paper);
    return paper != null;
  }

  Score _details(Score s, SectionValue v) {
    final d = ((v.data as Map?) ?? const {}).cast<String, Object?>();
    final fields = {...d}
      ..remove('marks')
      ..remove('practice');
    // Left out when there are none: the ones here go then.
    final here = s.toJson()..remove('categories');
    final out = Score.fromJson({...here, ...fields});
    final marks = (d['marks'] as Map?)?.cast<String, Object?>() ?? const {};
    if (marks.isEmpty) {
      AppStorage.remove('marks/${s.id}');
    } else {
      SectionStamper.writeSynced('marks/${s.id}', marks);
    }
    final practice = (d['practice'] as Map?)?.cast<String, Object?>();
    final doc = {...?AppStorage.read('practice/${s.id}')};
    for (final k in practiceDetailKeys) {
      if (practice?[k] case final v?) {
        doc[k] = v;
      } else if (k == 'tuner' && doc[k] != null) {
        // Put back to how it starts out. With none, the score would take
        // this device's last tuning.
        doc[k] = startTuner(out.keySignature);
      } else {
        doc.remove(k);
      }
    }
    _writePractice(s.id, doc);
    return out;
  }

  Score _midi(Score s, SectionValue v) {
    final d = (v.data as Map?)?.cast<String, Object?>();
    final hub = MidiHub.shared;
    if (d == null) {
      hub.scores.remove(s.id);
    } else {
      List<MidiMessage> messages(Object? l) => [
        for (final m in (l as List?) ?? const [])
          MidiMessage.fromJson((m as Map).cast()),
      ];
      final t = d['trigger'];
      hub.scores[s.id] = ScoreMidi(
        output: d['output'] as String?,
        messages: messages(d['messages']),
        trigger: t is Map ? MidiMessage.fromJson(t.cast()) : null,
      );
    }
    _midiChanged = true;
    return s;
  }

  Score _annotations(Score s, SectionValue v, SidePlan plan) {
    final d = v.data;
    if (d == null) {
      AppStorage.remove('ink/${s.id}');
      return s.copyWith(annotated: false);
    }
    final ink = ((_stamps.toLocal(d, plan.stamps) as Map?) ?? const {})
        .cast<String, Object?>();
    // Layers stay shown or hidden as they are here; a new one that holds
    // another device's version starts out hidden.
    final shown = {
      for (final l in AnnotationLayer.listFromJson(
        AppStorage.readInkLayers(s.id),
      ))
        l.id: l.visible,
    };
    bool visible(Object? id) =>
        shown[id] ?? !(id is int && AnnotationLayer.isKept(id));
    SectionStamper.writeSynced('ink/${s.id}', {
      ...ink,
      if (ink['layers'] case final List<Object?> layers)
        'layers': [
          for (final l in layers)
            if (l is Map) {...l, 'visible': visible(l['id'])} else l,
        ],
    });
    return s.copyWith(
      annotated: ink.entries.any(
        (e) => int.tryParse(e.key) != null && (e.value as List).isNotEmpty,
      ),
    );
  }

  /// Deletes library file [rel], keeping what it holds for this sync.
  Future<void> _dropFile(String rel) async {
    final f = AppStorage.file(rel);
    if (!f.existsSync()) return;
    await _setAside(rel, f);
    try {
      await f.delete();
    } on FileSystemException {
      // In use: it stays, listed nowhere.
    }
  }

  void _writePractice(int id, Map<String, Object?> doc) {
    _practice.add(id);
    if (doc.isEmpty) {
      AppStorage.remove('practice/$id');
    } else {
      SectionStamper.writeSynced('practice/$id', doc);
    }
  }
}
