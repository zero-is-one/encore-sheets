part of 'applier.dart';

/// Writing the tracks linked to scores.
extension on LocalApplier {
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
}
