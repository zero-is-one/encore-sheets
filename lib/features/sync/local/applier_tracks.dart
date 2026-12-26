part of 'applier.dart';

/// Writing the tracks linked to scores.
extension on LocalApplier {
  /// Puts in the track of [op]'s score, once the rest of all scores is.
  /// False when it has none, or it stays as it is here.
  Future<bool> _putTrack(_ScorePuts puts, PutScore op) async {
    const audio = ScoreSection.audio;
    final uid = op.score.uid;
    final v = op.score.sections[audio];
    if (v == null) return false;
    puts.flush();
    final s = puts.byUid(uid);
    if (s == null) return false;
    await _audio(s, v, keep: op.keepsTrack);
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

  /// Puts track [v] on [s]. The one there leaves it, unless it's to [keep]:
  /// then the score has both.
  Future<void> _audio(Score s, SectionValue v, {required bool keep}) async {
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
          if (e.key != 'file' && e.key != missingFile) e.key: e.value,
      };
      if (path != null) put = {...track, 'path': path};
    }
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
      if (keep && AppStorage.file(was).existsSync()) {
        _keepTrack(s.id, was, old!);
      } else if (audio.byFile(was) case final item?) {
        audio.detach(item.id, s.id);
      } else if (was.startsWith('audio/${s.id}/track')) {
        // Never opened here, so nothing else has it or lists it.
        await _dropFile(was);
      }
    }
  }

  /// Leaves recording [file], the track of score [id] until now ([was]), on
  /// it, with its page turns.
  void _keepTrack(int id, String file, Map<String, Object?> was) {
    final audio = AudioLibrary.shared;
    final item =
        audio.byFile(file) ??
        audio.adopt(
          name: was['name'] as String? ?? 'Recording',
          file: file,
          length: Duration(milliseconds: was['ms'] as int? ?? 0),
        );
    audio.attach(item.id, id);
    final doc = AppStorage.read('practice/$id');
    final cues = (doc?['cues'] as Map?)?.cast<String, Object?>();
    final own = was['cues'];
    if (own is! List || own.isEmpty || cues?['lib:${item.id}'] != null) return;
    _writePractice(id, {
      ...?doc,
      'cues': {...?cues, 'lib:${item.id}': own},
    });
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
      if (v == null || s == null || op.keepsTrack) continue;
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
}
