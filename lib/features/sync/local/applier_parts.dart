part of 'applier.dart';

/// Writing each part of a score.
extension on LocalApplier {
  /// Puts [op]'s score in the library. False when a new score can't be
  /// added (its PDF isn't available).
  Future<bool> _putScore(_ScorePuts puts, PutScore op, SidePlan plan) async {
    final incoming = op.score;
    final existing = puts.byUid(incoming.uid);
    final id = existing?.id ?? puts.nextId();
    var s =
        existing ??
        Score(
          id: id,
          title: incoming.title,
          uid: incoming.uid,
          addedAt: DateTime.now(),
        );
    final parts = incoming.sections;
    if (existing == null && !_canShow(parts[ScoreSection.document])) {
      onEvent?.call(SyncEvent(SyncEventKind.noPdf, name: incoming.title));
      return false;
    }
    if (existing != null) {
      await _keepVersion(existing, parts[ScoreSection.document]);
    }
    for (final MapEntry(key: section, value: v) in parts.entries) {
      s = switch (section) {
        ScoreSection.document => await _document(s, v),
        ScoreSection.details => _details(s, v),
        ScoreSection.groups => s.copyWith(
          libraries: [
            ...?((v.data as Map?)?['libraries'] as List?)?.cast<String>(),
          ],
        ),
        // Older devices' display options per score: no longer kept.
        ScoreSection.display => s,
        ScoreSection.midi => _midi(s, v),
        ScoreSection.annotations => _annotations(s, v, plan),
        ScoreSection.audio => await _audio(s, v),
      };
      s = s.stamped([section], v.at.toLocal());
    }
    if (existing == null) s = s.copyWith(title: incoming.title);
    puts.put(s);
    return true;
  }

  /// Keeps [s] in the Trash as an earlier version when [doc] brings
  /// another PDF for it (its pages were changed on another device), before
  /// any of its parts are replaced.
  Future<void> _keepVersion(Score s, SectionValue? doc) async {
    final pdf = FileRef.inData(doc?.data, 'pdf');
    if (pdf == null || s.isItem || files(pdf.hash) == null) return;
    final rel = 'scores/${s.id}.pdf';
    if (s.file != rel || !AppStorage.file(rel).existsSync()) return;
    if ((await fingerprints.of(rel))?.hash == pdf.hash) return;
    await keepEarlierVersion(s);
  }

  /// A new score can be shown: it's an item, a bundled asset, or its PDF
  /// is here.
  bool _canShow(SectionValue? doc) {
    final d = doc?.data;
    if (d is! Map) return false;
    if (d['item'] != null || d['asset'] != null) return true;
    final pdf = FileRef.inData(d, 'pdf');
    return pdf != null && files(pdf.hash) != null;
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
    } else if (d['asset'] case final String asset) {
      out = out.copyWith(file: asset);
    } else if (FileRef.inData(d, 'pdf') case final pdf?) {
      final rel = 'scores/${s.id}.pdf';
      if (await _place(pdf, rel)) {
        out = out.copyWith(file: rel);
        Library.bumpRevision(s.id);
      }
    }
    return out;
  }

  /// Puts the file [ref] at library path [rel]. False when it isn't
  /// available.
  Future<bool> _place(FileRef ref, String rel) async {
    final target = AppStorage.file(rel);
    if (target.existsSync() && (await fingerprints.of(rel))?.hash == ref.hash) {
      return true;
    }
    final source = files(ref.hash);
    if (source == null) return false;
    await target.parent.create(recursive: true);
    final tmp = File('${target.path}.sync');
    await source.copy(tmp.path);
    if (target.existsSync()) await target.delete();
    await tmp.rename(target.path);
    fingerprints.record(rel, ref.hash);
    return true;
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
    final out = Score.fromJson({...s.toJson(), ...fields});
    final marks = (d['marks'] as Map?)?.cast<String, Object?>() ?? const {};
    if (marks.isEmpty) {
      AppStorage.remove('marks/${s.id}');
    } else {
      AppStorage.write('marks/${s.id}', marks);
    }
    final practice = (d['practice'] as Map?)?.cast<String, Object?>();
    final doc = {...?AppStorage.read('practice/${s.id}')};
    for (final k in practiceDetailKeys) {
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
    AppStorage.write('ink/${s.id}', {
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

  Future<Score> _audio(Score s, SectionValue v) async {
    final d = (v.data as Map?)?.cast<String, Object?>();
    final doc = {...?AppStorage.read('practice/${s.id}')};
    final old = (doc['track'] as Map?)?.cast<String, Object?>();
    if (d == null) {
      doc.remove('track');
    } else {
      var path = old?['path'] as String?;
      if (FileRef.inData(d, 'file') case final ref?) {
        final rel = 'audio/${s.id}/track.${ref.ext.isEmpty ? 'm4a' : ref.ext}';
        if (await _place(ref, rel)) path = rel;
      }
      final track = {
        for (final e in d.entries)
          if (e.key != 'file') e.key: e.value,
      };
      if (path != null) {
        doc['track'] = {...track, 'path': path};
      } else {
        doc.remove('track');
      }
    }
    _writePractice(s.id, doc);
    return s;
  }

  void _writePractice(int id, Map<String, Object?> doc) {
    if (doc.isEmpty) {
      AppStorage.remove('practice/$id');
    } else {
      AppStorage.write('practice/$id', doc);
    }
  }
}
