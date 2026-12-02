import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';

import '../../../core/storage/app_storage.dart';
import 'practice_tools.dart';

/// A score's recordings, linked track and metronome and tuner settings,
/// saved in `practice/<id>.json` with the files under `audio/<id>/`.
abstract final class PracticeStore {
  static String _doc(int id) => 'practice/$id';

  static void load(int id, PracticeTools t) {
    final j = AppStorage.read(_doc(id));
    if (j == null) return;
    if (j['metronome'] case final Map<Object?, Object?> m) {
      t.metronome.restore(m.cast());
    }
    if (j['tuner'] case final Map<Object?, Object?> m) t.restoreTuner(m.cast());
    for (final take in (j['takes'] as List?) ?? const []) {
      final m = (take as Map).cast<String, Object?>();
      final path = m['path'] as String?;
      if (path == null || !AppStorage.file(path).existsSync()) continue;
      t.takes.add((
        name: m['name'] as String? ?? 'Take',
        length: Duration(milliseconds: m['ms'] as int? ?? 0),
        path: AppStorage.file(path).path,
      ));
    }
    final track = (j['track'] as Map?)?.cast<String, Object?>();
    if (track == null) return;
    final a = t.track
      ..speed = (track['speed'] as num?)?.toDouble() ?? 1
      ..pitch = track['pitch'] as int? ?? 0
      ..keepPlayingAcrossScores = track['keep'] as bool? ?? false;
    a.cues.addAll([
      for (final c in (track['cues'] as List?) ?? const [])
        (
          page: (c as Map)['page'] as int,
          at: Duration(milliseconds: c['ms'] as int? ?? 0),
        ),
    ]);
    final file = track['path'] as String?;
    if (file != null) {
      unawaited(
        a.restore(
          AppStorage.file(file).path,
          track['name'] as String? ?? 'Recording',
          Duration(milliseconds: track['ms'] as int? ?? 0),
        ),
      );
    }
  }

  static String _relative(String path) {
    final root = AppStorage.root!.path;
    return path.startsWith(root)
        ? path.substring(root.length + 1).replaceAll('\\', '/')
        : path;
  }

  static void save(int id, PracticeTools t) {
    if (!AppStorage.persistent) return;
    final a = t.track;
    AppStorage.write(_doc(id), {
      'metronome': t.metronome.toJson(),
      'tuner': t.tunerJson(),
      'takes': [
        for (final take in t.takes)
          if (take.path case final p?)
            {
              'name': take.name,
              'ms': take.length.inMilliseconds,
              'path': _relative(p),
            },
      ],
      'track': a.path == null
          ? null
          : {
              'path': _relative(a.path!),
              'name': a.name,
              'ms': a.length.inMilliseconds,
              'speed': a.speed,
              'pitch': a.pitch,
              'keep': a.keepPlayingAcrossScores,
              'cues': [
                for (final c in a.cues)
                  {'page': c.page, 'ms': c.at.inMilliseconds},
              ],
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

  static void deleteTake(int id, PracticeTools t, Take take) {
    if (take.path case final p?) {
      final f = File(p);
      if (f.existsSync()) f.deleteSync();
    }
    save(id, t);
  }

  /// Asks for an audio file, copies it next to score [id]'s other audio
  /// and links it. False when cancelled or unplayable.
  static Future<bool> pickTrack(
    int id,
    PracticeTools t, {
    required String fileTypeLabel,
  }) async {
    final picked = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: fileTypeLabel,
          extensions: ['mp3', 'm4a', 'aac', 'wav', 'flac', 'ogg'],
          mimeTypes: ['audio/*'],
          uniformTypeIdentifiers: ['public.audio'],
        ),
      ],
    );
    if (picked == null) return false;
    final ext = picked.name.contains('.') ? picked.name.split('.').last : 'm4a';
    final f = AppStorage.file('audio/$id/track.$ext');
    await f.parent.create(recursive: true);
    await f.writeAsBytes(await picked.readAsBytes(), flush: true);
    final title = picked.name.replaceAll(RegExp(r'\.[^.]+$'), '');
    final ok = await t.track.linkFile(f.path, title);
    save(id, t);
    return ok;
  }
}
