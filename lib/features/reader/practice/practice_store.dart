import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show mapEquals, setEquals;

import '../../../core/storage/app_storage.dart';
import 'practice_mix.dart';
import 'practice_tools.dart';

/// A score's recordings, audio settings and metronome and tuner settings,
/// saved in `practice/<id>.json` with the recordings under `audio/<id>/`.
/// Its other audio is in the shared [AudioLibrary]; the first of that is
/// also written as `track` (path, name, length, settings and page turns), the shape sync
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
          name: m['name'] as String? ?? 'Recording',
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
    final on = PracticeMix.restore(player, a);
    // Sync may have changed the track's since.
    _trackVolume(track, a);
    a.tickSomething();
    // The loop is of what played then, which may not all be here.
    if (on != null && !setEquals(on, a.ticked)) return;
    _restoreLoop(t.track, player);
  }

  /// Takes in the settings and track sync wrote for score [id], open in
  /// [t]. What plays goes on. No metronome settings: they were put back to
  /// how they start out.
  static void reload(int id, PracticeTools t) {
    final j = AppStorage.read(_doc(id)) ?? const {};
    _loadTools({
      ...j,
      'metronome': {...t.freshMetronome, ...?(j['metronome'] as Map?)},
    }, t);
    // Handed on, the player is the next score's.
    if (t.audio.released) return;
    final track = (j['track'] as Map?)?.cast<String, Object?>();
    if (track != null) _restoreSettings(t.track, track);
    _joinTrack(id, track, t.audio);
    _trackVolume(track, t.audio);
    t.audio
      ..filesArrived()
      ..tickSomething();
  }

  /// Another app's settings were just added to score [id]'s, with audio
  /// when [track]: tools open on it go on with them. Audio playing there
  /// already keeps its own. Sync carries the audio from now on.
  static void takeImported(int id, {required bool track}) {
    AudioLibrary.shared.nameTrack(id);
    final t = PracticeTools.openFor(id);
    final j = AppStorage.read(_doc(id));
    if (t == null || j == null) return;
    _loadTools(j, t);
    final player = (j['player'] as Map?)?.cast<String, Object?>();
    if (!track || player == null || t.audio.released) return;
    final key = player['current'] as String?;
    t.audio.tickSomething(preferred: key);
    if (t.audio.current?.key != key) return;
    _restoreSettings(t.track, player);
    _restoreLoop(t.track, player);
  }

  static void _restoreLoop(AudioTrack track, Map<String, Object?>? player) {
    final loopA = player?['loopA'] as int?;
    final loopB = player?['loopB'] as int?;
    // An end at the start was saved once: it would never play on.
    if (loopA == null || loopB == null || loopB <= loopA) return;
    track
      ..loopA = Duration(milliseconds: loopA)
      ..loopB = Duration(milliseconds: loopB);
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
      final key = 'lib:${item.id}';
      if (track['cues'] case final cues?) {
        a.setCues({...a.cueMap, key: cuesFromJson(cues)});
      }
    }
  }

  /// Plays the linked [track], in the library by now, as loud as it says.
  static void _trackVolume(Map<String, Object?>? track, ScoreAudio a) {
    if (track case {'path': final String file, 'volume': final num v}) {
      final key = 'lib:${a.library.byFile(file)!.id}';
      v >= 1 ? a.volumes.remove(key) : a.volumes[key] = v.toDouble();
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
    (double, int, int) heard() => (p.speed, p.pitch, p.cents);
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
      // Only once they're set: recording says nothing about them.
      if (saved?['metronome'] != null ||
          !mapEquals(metronome, t.freshMetronome))
        'metronome': metronome,
      if (saved?['tuner'] != null || !mapEquals(tuner, t.freshTuner))
        'tuner': tuner,
      'takes': [for (final take in a.takes) ?_takeJson(take)],
      'player': {...settings, ...PracticeMix.toJson(a)},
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
              'volume': a.volumeOf('lib:${first.id}'),
              'cues': cuesToJson(a.cuesFor('lib:${first.id}')),
            },
    });
  }

  /// A new file for a recording of score [id].
  static String newTakePath(int id) {
    final f = AppStorage.file(
      'audio/$id/take_${DateTime.now().millisecondsSinceEpoch}.m4a',
    );
    f.parent.createSync(recursive: true);
    return f.path;
  }

  /// Puts a deleted recording of score [id], open nowhere, back in what's
  /// saved for it.
  static void putBackTake(int id, RemovedTake r) {
    final j = AppStorage.read(_doc(id));
    if (j == null) return;
    final takes = [...?(j['takes'] as List?)];
    if (_takeJson(r.take) case final saved?) {
      takes.insert(r.at.clamp(0, takes.length), saved);
    }
    AppStorage.write(_doc(id), {
      ...j,
      'takes': takes,
      if (r.cues.isNotEmpty)
        'cues': {
          ...?(j['cues'] as Map?)?.cast<String, Object?>(),
          r.key: cuesToJson(r.cues),
        },
      'player': PracticeMix.withTake(
        (j['player'] as Map?)?.cast<String, Object?>() ?? const {},
        r,
      ),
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

  /// Asks for audio files, copies them into the library and puts them on
  /// score [id]. False when cancelled. The score may be
  /// closed by then, or open in other tools than [t]'s: those get it.
  static Future<bool> pickAudio(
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
    final added = <String>[];
    (Object, StackTrace)? failed;
    for (final f in picked) {
      try {
        final item = await t.audio.library.importFile(f, score: id);
        added.add(item.id);
      } on Object catch (e, stack) {
        // The others may still do.
        failed ??= (e, stack);
      }
    }
    // Closed: the library has put them on the score already.
    if (PracticeTools.openFor(id) case final open? when added.isNotEmpty) {
      open.audio.addFromLibrary(added);
      save(id, open);
    } else if (added.isNotEmpty) {
      t.audio.library.nameTrack(id);
    }
    if (failed case (final e, final stack)) Error.throwWithStackTrace(e, stack);
    return true;
  }
}
