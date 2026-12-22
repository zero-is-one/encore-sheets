import 'dart:io';

import '../../../core/models/score.dart';
import '../../../core/storage/app_storage.dart';
import '../../reader/practice/practice_tools.dart' as reader;
import '../ai_models.dart';
import '../audio_links.dart';
import 'tool_kit.dart';

/// One sound on a score: a recording made in the app ([take]) or an audio
/// track.
typedef _Sound = ({String id, String name, int seconds, File file, bool take});

/// A score's recordings and audio tracks: listing them, and getting one as
/// a link to download it from or as a sound in the answer.
abstract final class AudioTools {
  /// The largest file sent in an answer rather than by link.
  static const maxInline = 8 * 1024 * 1024;

  static final all = [
    McpTool(
      name: 'list_audio',
      title: 'List audio',
      description:
          'The recordings the user made of a score and the audio tracks on '
          'it: id, name, length in seconds (0: not known yet) and size.',
      properties: {'score_id': Schema.scoreId},
      required: ['score_id'],
      readOnly: true,
      run: (args, _) {
        final s = args.score('score_id', trashed: true);
        return {
          'score_id': s.id,
          'title': s.title,
          'audio': [for (final a in _on(s)) _json(a)],
        };
      },
    ),
    McpTool(
      name: 'get_audio',
      title: 'Get audio',
      description:
          'One recording or audio track of a score. as "link" (default): an '
          'address on the user\'s network to download the file from, good '
          'for ${AudioLinks.minutes} minutes. as "audio": the sound itself '
          'in the answer, up to ${maxInline ~/ (1024 * 1024)} MB; only if '
          'you can hear audio.',
      properties: {
        'score_id': Schema.scoreId,
        'id': Schema.string('From list_audio'),
        'as': {
          'type': 'string',
          'enum': ['link', 'audio'],
        },
      },
      required: ['score_id', 'id'],
      readOnly: true,
      run: _get,
    ),
  ];

  static Map<String, Object?> _json(_Sound a) => {
    'id': a.id,
    'name': a.name,
    'kind': a.take ? 'recording' : 'track',
    'seconds': a.seconds,
    'bytes': a.file.lengthSync(),
  };

  /// The sounds on [s] whose files are here.
  static List<_Sound> _on(Score s) {
    if (!AppStorage.persistent) return const [];
    return [
      for (final a in reader.AudioLibrary.shared.onScore(s.id))
        if (a.path case final path?)
          (
            id: a.id,
            name: a.name,
            seconds: a.length.inSeconds,
            file: File(path),
            take: a.fromTake,
          ),
      ..._takes(s),
    ].where((a) => a.file.existsSync()).toList();
  }

  static Iterable<_Sound> _takes(Score s) {
    _Sound take(String name, Duration length, File file) => (
      id: file.uri.pathSegments.last,
      name: name,
      seconds: length.inSeconds,
      file: file,
      take: true,
    );
    // One just recorded is in the open tools before it's saved.
    if (reader.PracticeTools.openFor(s.id) case final open?) {
      return [
        for (final t in open.audio.takes)
          if (t.path case final path?) take(t.name, t.length, File(path)),
      ];
    }
    final saved = AppStorage.read('practice/${s.id}')?['takes'];
    return [
      for (final t in saved is List ? saved : const <Object?>[])
        if (t case {'path': final String path})
          take(
            t['name'] as String? ?? 'Take',
            Duration(milliseconds: t['ms'] as int? ?? 0),
            AppStorage.file(path),
          ),
    ];
  }

  static Future<Map<String, Object?>> _get(
    Map<String, Object?> args,
    AiAssistant by,
  ) async {
    final s = args.score('score_id', trashed: true);
    final id = args.requiredText('id');
    final sound = _on(s).where((a) => a.id == id).firstOrNull;
    if (sound == null) {
      throw ToolError('No audio "$id" on this score. Use list_audio.');
    }
    final mime = AudioLinks.mimeOf(sound.file.path);
    final about = {..._json(sound), 'mime_type': mime};
    switch (args.text('as') ?? 'link') {
      case 'link':
        return {
          ...about,
          'url': AudioLinks.add(sound.file, name: sound.name, by: by),
          'minutes': AudioLinks.minutes,
        };
      case 'audio':
        if (sound.file.lengthSync() > maxInline) {
          throw ToolError('It\'s too large for an answer: get it as a link');
        }
        final ToolAudio audio = (
          bytes: await sound.file.readAsBytes(),
          mime: mime,
        );
        return {...about, toolAudio: audio};
    }
    throw ToolError('as must be link or audio');
  }
}
