part of 'applier.dart';

/// Writing each part of a score.
extension on LocalApplier {
  /// Puts [op]'s score in the library. False when a new score can't be
  /// added (its PDF, or a piece's book, isn't available).
  Future<bool> _putScore(_ScorePuts puts, PutScore op, SidePlan plan) async {
    final incoming = op.score;
    if (puts.byUid(incoming.uid)?.id case final id?) {
      await _saveEdits(['marks/$id', 'ink/$id', 'practice/$id', 'midi']);
    }
    var parts = await _partsOf(puts, op, plan);
    if (_deletedSince(puts, incoming.uid) ||
        incoming.isItem &&
            (_deletedSince(puts, incoming.parent) ||
                _ownPages.contains(incoming.parent) ||
                _pagesMoved(puts, incoming.parent))) {
      return false;
    }
    final existing = puts.byUid(incoming.uid);
    if (existing != null) {
      parts = _notEdited(existing, parts);
      if (parts.isEmpty) return false;
    }
    // Put in after all else ([_putTrack]).
    parts = {...parts}..remove(ScoreSection.audio);
    if (parts.isEmpty) return false;
    if (existing == null &&
        !(_canShow(parts[ScoreSection.document]) &&
            (!incoming.isItem ||
                puts.byUid(incoming.parent) != null &&
                    // Its book kept other pages than it's of.
                    _pagesTaken[incoming.parent] != false))) {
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
      try {
        s = (await _document(s, v)).stamped([document], v.at.toLocal());
        _hadPages[s.uid] = s.edited[document];
      } on _PagesHeld {
        _ownPages.add(s.uid);
        return false;
      }
    }
    parts = _onOwnLayers(s, parts, plan);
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
    if (existing == null) {
      // The parts it came without are as good as never set here: the first
      // sync that takes them in must not find them newer.
      s = s.copyWith(title: incoming.title).stamped([
        for (final section in ScoreSection.values)
          if (!parts.containsKey(section)) section,
      ], DateTime.utc(1970));
    }
    if (existing != null && puts.lib.isTrashed(existing.id)) {
      puts.back(existing.id);
    }
    puts.put(
      s,
      was: existing == null ? null : _before(existing),
      sections: parts.keys.toSet(),
    );
    return true;
  }

  /// Puts in the track of [op]'s score, once the rest of all scores is.
  /// False when it has none, or it stays as it is here.
  Future<bool> _putTrack(_ScorePuts puts, PutScore op, SidePlan plan) async {
    const audio = ScoreSection.audio;
    final uid = op.score.uid;
    if (!op.sections.contains(audio) || _ownPages.contains(uid)) return false;
    final v = (await _partsOf(puts, op, plan))[audio];
    if (v == null || _deletedSince(puts, uid)) return false;
    puts.flush();
    final found = puts.byUid(uid);
    if (found == null) return false;
    await _saveEdits(['practice/${found.id}']);
    final s = puts.byUid(uid)!;
    final had = _had[uid];
    // Edited since this began.
    final at = had == null ? DateTime.utc(1970) : had.edited[audio];
    if (s.edited[audio] != at || !await _audio(s, v)) return false;
    _oldTurns.remove(uid);
    if (puts.lib.isTrashed(s.id) && _hadTrashed.contains(uid)) puts.back(s.id);
    // A track whose file isn't here yet: having none is no edit.
    final none =
        v.data != null && AppStorage.read('practice/${s.id}')?['track'] == null;
    puts.put(
      s.stamped([audio], none ? DateTime.utc(1970) : v.at.toLocal()),
      was: s,
      sections: const {audio},
    );
    return true;
  }

  /// The parts of [op]'s score that are put in.
  Future<Map<ScoreSection, SectionValue>> _partsOf(
    _ScorePuts puts,
    PutScore op,
    SidePlan plan,
  ) async {
    if (_parts[op] case final done?) return done;
    final existing = puts.byUid(op.score.uid);
    final sent = op.score.sections;
    if (existing != null && op.isNew) {
      if (op.keepsNewer && puts.lib.isTrashed(existing.id)) {
        return _parts[op] = await _newerThan(existing, op.score, plan);
      }
      if (puts.lib.isTrashed(existing.id)) {
        return _parts[op] = await _onPagesHere(existing, op.score);
      }
    } else if (existing != null &&
        !op.score.isItem &&
        sent.containsKey(ScoreSection.document)) {
      _pagesTaken[op.score.uid] = true;
    }
    return _parts[op] = sent;
  }

  /// Keeps [s] in the Trash as an earlier version when [doc] brings
  /// another PDF for it (its pages were changed on another device), before
  /// any of its parts are replaced.
  Future<void> _keepVersion(Score s, SectionValue? doc) async {
    final pdf = FileRef.inData(doc?.data, 'pdf');
    if (pdf == null || s.isItem || _source(pdf.hash) == null) return;
    final rel = _ownFile(s);
    if (rel == null || !AppStorage.file(rel).existsSync()) return;
    if ((await fingerprints.of(rel))?.hash == pdf.hash) return;
    await keepEarlierVersion(s);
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

  Future<Score> _document(Score s, SectionValue v) async {
    final d = ((v.data as Map?) ?? const {}).cast<String, Object?>();
    var out = s.copyWith(pages: d['pages'] as int? ?? s.pages);
    if (d['item'] case final Map<Object?, Object?> item) {
      out = out.copyWith(
        parent: item['parent'] as String? ?? '',
        from: item['from'] as int? ?? 0,
        to: item['to'] as int? ?? 0,
      );
      // On other pages of the same book.
      if ((out.from, out.to) != (s.from, s.to) &&
          out.parent == s.parent &&
          !_replaced.contains(s.parent)) {
        SectionStamper.quietlySync(
          () => PracticeCues.remapPages(s.id, [
            for (var p = out.from; p <= out.to; p++)
              p >= s.from && p <= s.to ? p - s.from : null,
          ]),
        );
      }
    } else if (d['asset'] case final String asset) {
      out = out.copyWith(file: asset);
    } else if (FileRef.inData(d, 'pdf') case final pdf?) {
      final rel = _ownFile(s) ?? 'scores/${s.id}.pdf';
      final was = (await fingerprints.of(rel))?.hash;
      if (await _place(pdf, rel, before: () => _keepEdits(s, v))) {
        out = out.copyWith(file: rel);
        // One that was missing comes back dated as the pages here, or just
        // after them.
        final since = v.at.difference(s.editedAt(ScoreSection.document));
        final other = was == null
            ? out.pages != s.pages || since > const Duration(milliseconds: 1)
            : was != pdf.hash;
        if (other) {
          final lib = Library.shared;
          _repaged.addAll([
            s.id,
            for (final i in [...lib.itemsOf(s), ...lib.trashedItemsOf(s)]) i.id,
          ]);
        }
        Library.bumpRevision(s.id);
      }
    }
    return out;
  }

  /// Puts the file [ref] at library path [rel]. False when it isn't
  /// available. [before] is called just before another one there goes.
  Future<bool> _place(
    FileRef ref,
    String rel, {
    Future<void> Function()? before,
  }) async {
    final target = AppStorage.file(rel);
    if (target.existsSync() && (await fingerprints.of(rel))?.hash == ref.hash) {
      return true;
    }
    final source = _source(ref.hash);
    if (source == null) return false;
    await target.parent.create(recursive: true);
    final tmp = File('${target.path}.sync');
    Library.filesReplacing?.call();
    await source.copy(tmp.path);
    try {
      await before?.call();
    } on Object {
      await tmp.delete();
      rethrow;
    }
    await _setAside(rel, target);
    if (target.existsSync()) await _deleteOpen(target);
    await tmp.rename(target.path);
    forgetReplaced(target);
    fingerprints.record(rel, ref.hash);
    return true;
  }

  /// Deletes [target], which may be the PDF in the reader: Windows doesn't
  /// delete a file that's open, so the reader lets go of it then, until
  /// [_refresh].
  Future<void> _deleteOpen(File target) async {
    for (var tries = 0; ; tries++) {
      try {
        await target.delete();
        return;
      } on FileSystemException catch (e) {
        // ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION.
        if (tries == 20 || !const {32, 33}.contains(e.osError?.errorCode)) {
          rethrow;
        }
        if (_reopen == null) {
          _reopen = OpenDocuments.close();
          PageTextIndex.performing(this, true);
        }
        // Closing takes a moment.
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  }

  /// The hash of every file [plan] puts somewhere: also the ones it lists
  /// no transfer for, as the library has them.
  Set<String> _filesIn(SidePlan plan) => {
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
  };

  /// The file with [hash]: one this sync replaced, received or here.
  File? _source(String hash) => _aside[hash] ?? files(hash);

  /// Keeps a copy of [target] (library path [rel]), about to be replaced,
  /// when another change of this sync needs what it holds.
  Future<void> _setAside(String rel, File target) async {
    final was = (await fingerprints.of(rel))?.hash;
    if (was == null || !_needed.contains(was) || _aside.containsKey(was)) {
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
    final had = _hadPractice[s.uid];
    for (final k in practiceDetailKeys) {
      // Changed by the user since this began.
      if (had != null && contentKey(doc[k]) != contentKey(had[k])) continue;
      if (practice?[k] case final v?) {
        doc[k] = v;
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

  /// Puts track [v] on [s]. False when the user chose another meanwhile.
  Future<bool> _audio(Score s, SectionValue v) async {
    final d = (v.data as Map?)?.cast<String, Object?>();
    Map<String, Object?>? read() => AppStorage.read('practice/${s.id}');
    final old = (read()?['track'] as Map?)?.cast<String, Object?>();
    Map<String, Object?>? put;
    if (d != null) {
      var path = old?['path'] as String?;
      if (FileRef.inData(d, 'file') case final ref?) {
        path = await _trackOf(s.id, ref) ?? await _newTrack(s.id, ref) ?? path;
      }
      final track = {
        for (final e in d.entries)
          if (e.key != 'file') e.key: e.value,
      };
      if (path != null) put = {...track, 'path': path};
    }
    // As it is by now: a take may have been recorded meanwhile, or another
    // track chosen.
    await _saveEdits(['practice/${s.id}']);
    if (contentKey(read()?['track']) != contentKey(old)) return false;
    _writePractice(
      s.id,
      {...?read()}
        ..remove('track')
        ..addAll({'track': ?put}),
    );
    // The reader lists a score's tracks from the audio library: one
    // removed or replaced on the other side leaves the score there too.
    final was = old?['path'] as String?;
    if (was != null && was != put?['path']) {
      final audio = AudioLibrary.shared;
      if (audio.byFile(was) case final item?) {
        audio.detach(item.id, s.id);
      } else if (was.startsWith('audio/${s.id}/track')) {
        // Never opened here, so nothing else has it or lists it.
        await _dropFile(was);
      }
    }
    return true;
  }

  /// The files of tracks [plan] deletes here, as [_audio] does: ones it
  /// takes off or replaces that nothing else has.
  Future<Set<String>> _tracksGoing(SidePlan plan) async {
    final lib = Library.shared;
    final before = {
      for (final op in plan.ops)
        if (op is ReUid) op.to: op.from,
    };
    final out = <String>{};
    for (final op in plan.ops.whereType<PutScore>()) {
      final v = op.score.sections[ScoreSection.audio];
      final uid = op.score.uid;
      final s = lib.scoreByUid(uid) ?? lib.scoreByUid(before[uid] ?? uid);
      if (v == null || s == null) continue;
      final track = AppStorage.read('practice/${s.id}')?['track'] as Map?;
      final was = track?['path'] as String?;
      if (was == null ||
          !was.startsWith('audio/${s.id}/track') ||
          AudioLibrary.shared.byFile(was) != null) {
        continue;
      }
      final ref = FileRef.inData(v.data, 'file');
      // Only its name or cues change.
      if (v.data != null && ref == null) continue;
      if (ref != null &&
          (await fingerprints.of(was))?.hash == ref.hash &&
          await _trackOf(s.id, ref) == null) {
        continue;
      }
      out.add(was);
    }
    return out;
  }

  /// The file of the track with [ref]'s content that's on score [id]
  /// already, if there is one.
  Future<String?> _trackOf(int id, FileRef ref) async {
    for (final a in AudioLibrary.shared.onScore(id)) {
      if (a.file case final file?) {
        if ((await fingerprints.of(file))?.hash == ref.hash) return file;
      }
    }
    return null;
  }

  /// Puts the track with [ref]'s content in a file of its own for score
  /// [id]: another score may use the one that's there. Null when it isn't
  /// available.
  Future<String?> _newTrack(int id, FileRef ref) async {
    final ext = ref.ext.isEmpty ? 'm4a' : ref.ext;
    final plain = 'audio/$id/track.$ext';
    final there = (await fingerprints.of(plain))?.hash;
    final rel = there == null || there == ref.hash
        ? plain
        : 'audio/$id/track-${ref.hash}.$ext';
    return await _place(ref, rel) ? rel : null;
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
