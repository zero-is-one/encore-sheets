import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show mapEquals;

import '../../../core/storage/app_storage.dart';
import 'practice_tools.dart';

/// A score's takes, audio settings and metronome and tuner settings, saved
/// in `practice/<id>.json` with the takes under `audio/<id>/`. Its tracks
/// are in the shared [AudioLibrary]; the first of them is also written as
/// `track` (path, name, length, settings and page turns), the shape sync
/// carries between devices, and a `track` that arrives that way joins the
/// library.
abstract final class PracticeStore {
  static String _doc(int id) => 'practice/$id';

  static void load(int id, PracticeTools t) {
    final j = AppStorage.read(_doc(id));
    final a = t.audio;
    if (j != null) {
      _loadTools(j, t);
      for (final take in (j['takes'] as List?) ?? const []) {
        final m = (take as Map).cast<String, Object?>();
        final path = m['path'] as String?;
        if (path == null) continue;
        final file = AppStorage.file(path);
        if (!file.existsSync()) a.awayTakes.add(file.path);
        a.takes.add((
          name: m['name'] as String? ?? 'Take',
          length: Duration(milliseconds: m['ms'] as int? ?? 0),
          path: file.path,
        ));
      }
      if (j['cues'] case final Map<Object?, Object?> m) {
        for (final e in m.entries) {
          a.cueMap[a.keyNow('${e.key}')] = cuesFromJson(e.value);
        }
      }
    }
    final track = (j?['track'] as Map?)?.cast<String, Object?>();
    final player = (j?['player'] as Map?)?.cast<String, Object?>();
    if ((track ?? player) case final s?) _restoreSettings(t.track, s);

    _joinTrack(id, track, a);
    final current = player?['current'] as String?;
    final key = current == null ? null : a.keyNow(current);
    a.ensureCurrent(preferred: key);
    // The loop is the saved one's, which may not be here.
    if (key != null && a.currentKey != key) return;
    _restoreLoop(t.track, player);
  }

  /// Takes in the settings and track sync wrote for score [id], open in
  /// [t]. What plays goes on.
  static void reload(int id, PracticeTools t) {
    final j = AppStorage.read(_doc(id));
    if (j == null) return;
    _loadTools(j, t);
    // Handed on, the player is the next score's.
    if (t.audio.released) return;
    final track = (j['track'] as Map?)?.cast<String, Object?>();
    if (track != null) _restoreSettings(t.track, track);
    _joinTrack(id, track, t.audio);
    t.audio
      ..filesArrived()
      ..ensureCurrent();
  }

  /// Another app's settings were just added to score [id]'s, with a track
  /// when [track]: tools open on it go on with them. A track loaded there
  /// already keeps its own.
  static void takeImported(int id, {required bool track}) {
    final t = PracticeTools.openFor(id);
    final j = AppStorage.read(_doc(id));
    if (t == null || j == null) return;
    _loadTools(j, t);
    final player = (j['player'] as Map?)?.cast<String, Object?>();
    if (!track || player == null || t.audio.released) return;
    final key = player['current'] as String?;
    t.audio.ensureCurrent(preferred: key);
    if (t.audio.currentKey != key) return;
    _restoreSettings(t.track, player);
    _restoreLoop(t.track, player);
  }

  static void _restoreLoop(AudioTrack track, Map<String, Object?>? player) {
    final loopA = player?['loopA'] as int?;
    final loopB = player?['loopB'] as int?;
    if (loopA != null) track.loopA = Duration(milliseconds: loopA);
    // An end at the start was saved once: the track would never play on.
    if (loopB != null && loopB > (loopA ?? 0)) {
      track.loopB = Duration(milliseconds: loopB);
    }
  }

  static void _loadTools(Map<String, Object?> j, PracticeTools t) {
    if (j['metronome'] case final Map<Object?, Object?> m) {
      t.metronome.restore(m.cast());
    }
    if (j['tuner'] case final Map<Object?, Object?> m) {
      t.restoreTuner(m.cast());
    }
  }

  /// A linked [track] (from before the library, or from sync) joins it.
  static void _joinTrack(int id, Map<String, Object?>? track, ScoreAudio a) {
    final lib = a.library;
    if (track?['path'] case final String file) {
      final name = track!['name'] as String? ?? 'Recording';
      final item =
          lib.byFile(file) ??
          lib.adopt(
            name: name,
            file: file,
            length: Duration(milliseconds: track['ms'] as int? ?? 0),
          );
      if (item.name != name) lib.rename(item.id, name);
      lib.attach(item.id, id);
      if (track['cues'] case final cues?) {
        final key = 'lib:${item.id}';
        a.cueMap[key] = cuesFromJson(cues);
        // The loaded one's are in the player.
        if (key == a.currentKey) a.setCues({...a.cueMap});
      }
    }
  }

  /// Page turns as saved, and back ([cuesToJson]).
  static List<PageCue> cuesFromJson(Object? list) => [
    for (final c in (list as List?) ?? const [])
      (
        page: (c as Map)['page'] as int,
        at: Duration(milliseconds: c['ms'] as int? ?? 0),
      ),
  ];

  static List<Map<String, Object?>> cuesToJson(List<PageCue> cues) => [
    for (final c in cues) {'page': c.page, 'ms': c.at.inMilliseconds},
  ];

  static void _restoreSettings(AudioTrack p, Map<String, Object?> s) {
    (double, int, int, double) heard() => (p.speed, p.pitch, p.cents, p.volume);
    final was = heard();
    p
      ..speed = ((s['speed'] as num?)?.toDouble() ?? 1).clamp(
        AudioTrack.minSpeed,
        AudioTrack.maxSpeed,
      )
      ..pitch = ((s['pitch'] as int?) ?? 0).clamp(
        AudioTrack.minPitch,
        AudioTrack.maxPitch,
      )
      ..cents = ((s['cents'] as int?) ?? 0).clamp(
        AudioTrack.minCents,
        AudioTrack.maxCents,
      )
      ..volume = ((s['volume'] as num?)?.toDouble() ?? 1).clamp(0, 1)
      ..keepPlayingAcrossScores = s['keep'] as bool? ?? false
      ..stayOnScore = s['stay'] as bool? ?? false
      ..turnPages = s['turnPages'] as bool? ?? true
      ..loopOn = s['loopOn'] as bool? ?? true;
    if (heard() != was) p.applySettings();
  }

  static void save(int id, PracticeTools t) {
    if (!AppStorage.persistent) return;
    final a = t.audio;
    final p = t.track;
    final settings = {
      'speed': p.speed,
      'pitch': p.pitch,
      'cents': p.cents,
      'volume': p.volume,
      'keep': p.keepPlayingAcrossScores,
      'stay': p.stayOnScore,
      'turnPages': p.turnPages,
      'loopOn': p.loopOn,
    };
    // The track sync carries stays the same one while it's on the score.
    final saved = AppStorage.read(_doc(id));
    final carried = (saved?['track'] as Map?)?['path'];
    final tracks = a.library.onScore(id).where((i) => i.file != null);
    final first =
        tracks.where((i) => i.file == carried).firstOrNull ??
        tracks.firstOrNull;
    final metronome = t.metronome.toJson();
    final tuner = t.tunerJson();
    AppStorage.write(_doc(id), {
      // Only once they're set: recording a take says nothing about them.
      if (saved?['metronome'] != null ||
          !mapEquals(metronome, t.freshMetronome))
        'metronome': metronome,
      if (saved?['tuner'] != null || !mapEquals(tuner, t.freshTuner))
        'tuner': tuner,
      'takes': [for (final take in a.takes) ?_takeJson(take)],
      'player': {
        ...settings,
        'current': a.currentKey,
        if (p.loopA case final l?) 'loopA': l.inMilliseconds,
        if (p.loopB case final l?) 'loopB': l.inMilliseconds,
      },
      'cues': {
        for (final key in [
          for (final s in a.sources) s.key,
          for (final take in a.takes)
            if (a.awayTakes.contains(take.path)) ScoreAudio.takeKey(take),
        ])
          if (a.cuesFor(key) case final c when c.isNotEmpty) key: cuesToJson(c),
      },
      'track': first == null
          ? null
          : {
              'path': first.file,
              'name': first.name,
              'ms': first.length.inMilliseconds,
              ...settings,
              'cues': cuesToJson(a.cuesFor('lib:${first.id}')),
            },
    });
  }

  /// A new file for a take of score [id].
  static String newTakePath(int id) {
    final f = AppStorage.file(
      'audio/$id/take_${DateTime.now().millisecondsSinceEpoch}.m4a',
    );
    f.parent.createSync(recursive: true);
    return f.path;
  }

  /// Puts a deleted [take] of score [id], open nowhere, back at [at] in its
  /// saved takes, with its page turns.
  static void putBackTake(int id, Take take, int at, List<PageCue> cues) {
    final j = AppStorage.read(_doc(id));
    if (j == null) return;
    final takes = [...?(j['takes'] as List?)];
    if (_takeJson(take) case final saved?) {
      takes.insert(at.clamp(0, takes.length), saved);
    }
    AppStorage.write(_doc(id), {
      ...j,
      'takes': takes,
      if (cues.isNotEmpty)
        'cues': {
          ...?(j['cues'] as Map?)?.cast<String, Object?>(),
          ScoreAudio.takeKey(take): cuesToJson(cues),
        },
    });
  }

  static Map<String, Object?>? _takeJson(Take take) => switch (take.path) {
    null => null,
    final p => {
      'name': take.name,
      'ms': take.length.inMilliseconds,
      'path': AudioLibrary.relative(p),
    },
  };

  static void deleteTakeFile(Take take) {
    if (AppStorage.readOnly) return;
    if (take.path case final p?) {
      final f = File(p);
      if (f.existsSync()) f.deleteSync();
    }
  }

  /// Asks for audio files, copies them into the library, puts them on
  /// score [id] and loads the first. False when cancelled. The score may be
  /// closed by then, or open in other tools than [t]'s: those get it.
  static Future<bool> pickTrack(
    int id,
    PracticeTools t, {
    required String fileTypeLabel,
  }) async {
    final picked = await openFiles(
      acceptedTypeGroups: [
        XTypeGroup(
          label: fileTypeLabel,
          extensions: [
            'mp3',
            'm4a',
            'aac',
            'wav',
            'aif',
            'aiff',
            'flac',
            'ogg',
          ],
          mimeTypes: ['audio/*'],
          uniformTypeIdentifiers: ['public.audio'],
        ),
      ],
    );
    if (picked.isEmpty) return false;
    String? firstId;
    (Object, StackTrace)? failed;
    for (final f in picked) {
      try {
        final item = await t.audio.library.importFile(f, score: id);
        firstId ??= item.id;
      } on Object catch (e, stack) {
        // The others may still do.
        failed ??= (e, stack);
      }
    }
    // Closed: the library has put them on the score already.
    if ((firstId, PracticeTools.openFor(id)) case (final first?, final open?)) {
      open.audio.added(first);
      save(id, open);
    }
    if (failed case (final e, final stack)) Error.throwWithStackTrace(e, stack);
    return true;
  }
}
