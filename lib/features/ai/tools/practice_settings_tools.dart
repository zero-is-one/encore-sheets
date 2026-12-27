import '../../../core/models/score.dart';
import '../../../core/storage/app_storage.dart';
import '../../reader/practice/beat_unit.dart';
import '../../reader/practice/practice_tools.dart' as reader;
import '../ai_models.dart';
import '../ai_store.dart';
import 'backup_tools.dart';
import 'tool_kit.dart';

typedef _Metronome = reader.Metronome;
typedef _Track = reader.AudioTrack;

/// Each score's practice settings, kept with the score: the metronome's
/// tempo, meter, count in and autoturn, and the audio player's speed and
/// transposition. A score open in a reader gets the change at once
/// ([reader.PracticeTools.openFor]); any other has it saved for next time.
abstract final class PracticeSettingsTools {
  static const maxScores = 500;

  static final all = [
    McpTool(
      name: 'get_practice_settings',
      title: 'Get practice settings',
      description:
          'One score\'s practice settings: metronome (bpm, beats_per_bar: the '
          'top of the time signature, beat: the note bpm counts, quarter, '
          'eighth or dotted_quarter, clicks_per_beat: 1 is the beats only, '
          'more add quieter clicks between them, count_in_bars, autoturn_beats: beats before the metronome turns '
          'the page; 0 means off), the audio player\'s speed (1 is normal) '
          'and pitch (semitones), and the names of its audio.',
      properties: {'score_id': Schema.scoreId},
      required: ['score_id'],
      readOnly: true,
      run: (args, _) => _get(args.score('score_id', trashed: true)),
    ),
    McpTool(
      name: 'update_practice_settings',
      title: 'Update practice settings',
      description:
          'Changes practice settings of one or more scores, such as '
          'setting all etudes to 60 bpm. Give only the settings to change. '
          'bpm ${_Metronome.minBpm}–${_Metronome.maxBpm}; beats_per_bar '
          '1–16, the top of the time signature; beat, only in 6/8, 9/8 and '
          '12/8, eighth or dotted_quarter: without bpm the music keeps its '
          'speed; clicks_per_beat 1–4 (in 4/4, 2 is eighths, 3 triplets, 4 '
          'sixteenths), or 1, 3 or 6 with a dotted quarter; count_in_bars '
          '0–16 (0 turns it off); autoturn_beats 0–999 (0 turns it off); '
          'speed ${_Track.minSpeed}–${_Track.maxSpeed}; '
          'pitch ${_Track.minPitch}–${_Track.maxPitch} '
          'semitones. Needs a recent backup: see get_backup_status.',
      properties: {
        'changes': {
          'type': 'array',
          'maxItems': maxScores,
          'items': {
            'type': 'object',
            'properties': {
              'id': Schema.scoreId,
              'bpm': Schema.integer(
                'Metronome tempo',
                min: _Metronome.minBpm,
                max: _Metronome.maxBpm,
              ),
              'beats_per_bar': Schema.integer('Meter', min: 1, max: 16),
              'beat': {
                'type': 'string',
                'enum': [for (final (name, _) in _beats) name],
              },
              'clicks_per_beat': Schema.integer(
                'Clicks in each beat',
                min: 1,
                max: _mostClicks,
              ),
              'count_in_bars': Schema.integer('0 is off', min: 0, max: 16),
              'autoturn_beats': Schema.integer('0 is off', min: 0, max: 999),
              'speed': {
                'type': 'number',
                'minimum': _Track.minSpeed,
                'maximum': _Track.maxSpeed,
              },
              'pitch': Schema.integer(
                'Semitones',
                min: _Track.minPitch,
                max: _Track.maxPitch,
              ),
            },
            'required': ['id'],
          },
        },
        'skip_backup': Schema.skipBackup,
      },
      required: ['changes'],
      destructive: true,
      run: _update,
    ),
  ];

  static String _doc(int id) => 'practice/$id';

  /// The metronome's settings saved in [j], as it takes them.
  static Map<String, Object?> _metronome(Map<String, Object?>? j) =>
      _withMetronome(j, (_) {});

  static Map<String, Object?> _get(Score s) {
    final open = reader.PracticeTools.openFor(s.id);
    final Map<String, Object?> metronome;
    final Map<String, Object?> player;
    if (open != null) {
      metronome = open.metronome.toJson();
      player = {'speed': open.track.speed, 'pitch': open.track.pitch};
    } else {
      final j = AppStorage.read(_doc(s.id)) ?? const {};
      metronome = _metronome(j);
      player = {
        'speed': 1,
        'pitch': 0,
        // As the reader reads them: sync writes the track's only.
        ...?((j['track'] ?? j['player']) as Map?)?.cast<String, Object?>(),
      };
    }
    return {
      'score_id': s.id,
      'title': s.title,
      'metronome': {
        'bpm': metronome['bpm'],
        'beats_per_bar': metronome['meter'],
        'beat': _beatName(metronome),
        'clicks_per_beat': metronome['subdivision'],
        'count_in_bars': metronome['countIn'] == true
            ? metronome['countInBars']
            : 0,
        'autoturn_beats': metronome['autoturn'] == true
            ? metronome['beatsPerPage']
            : 0,
      },
      'audio': {
        'speed': player['speed'],
        'pitch': player['pitch'],
        'tracks': [
          if (AppStorage.persistent)
            for (final t in reader.AudioLibrary.shared.onScore(s.id))
              {'name': t.name, 'seconds': t.length.inSeconds},
        ],
      },
    };
  }

  static Map<String, Object?> _update(
    Map<String, Object?> args,
    AiAssistant by,
  ) {
    final raw = args['changes'];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('changes must list at least one score');
    }
    if (raw.length > maxScores) throw ToolError('At most $maxScores scores');
    // Check everything first: a mistake anywhere saves nothing.
    final edits = <(Score, _Change)>[];
    for (final (i, c) in raw.indexed) {
      if (c is! Map) throw ToolError('changes[$i] must be an object');
      final m = c.cast<String, Object?>();
      try {
        final s = m.score('id');
        final change = _Change.from(m);
        final meter =
            change.beatsPerBar ??
            reader.PracticeTools.openFor(s.id)?.metronome.meter ??
            _metronome(AppStorage.read(_doc(s.id)))['meter']! as int;
        if (change.dotted != null && !BeatUnit.hasChoice(meter)) {
          throw ToolError('beat can only be set in 6/8, 9/8 and 12/8');
        }
        edits.add((s, change));
      } on ToolError catch (e) {
        throw ToolError('changes[$i]: ${e.message}');
      }
    }
    if (!AppStorage.persistent) {
      throw ToolError('Practice settings aren’t saved in this library');
    }
    BackupTools.guard(args, by);
    for (final (s, c) in edits) {
      final open = reader.PracticeTools.openFor(s.id);
      if (open != null) {
        c.applyTo(open);
      } else {
        AppStorage.write(_doc(s.id), c.appliedTo(AppStorage.read(_doc(s.id))));
      }
    }
    AiStore.shared.report(
      by,
      AiActivityKind.practiceSettingsChanged,
      count: edits.length,
    );
    return {
      'changed': edits.length,
      'scores': [for (final (s, _) in edits) _get(s)],
    };
  }
}

/// The beats that can be chosen, by name, and whether each is dotted.
const _beats = [('eighth', false), ('dotted_quarter', true)];

/// The most clicks a beat can have: a dotted quarter's sixteenths.
final int _mostClicks = BeatUnit.dottedQuarter.clicks.last;

String _beatName(Map<String, Object?> metronome) => switch (BeatUnit.of(
  metronome['meter']! as int,
  dotted: metronome['dottedBeat'] == true,
)) {
  BeatUnit.quarter => 'quarter',
  BeatUnit.eighth => 'eighth',
  BeatUnit.dottedQuarter => 'dotted_quarter',
};

/// The metronome's settings saved in [j], with [change] made to them.
Map<String, Object?> _withMetronome(
  Map<String, Object?>? j,
  void Function(_Metronome) change,
) {
  final m = _Metronome();
  if (j?['metronome'] case final Map<Object?, Object?> saved) {
    m.restore(saved.cast());
  }
  change(m);
  final json = m.toJson();
  m.dispose();
  return json;
}

/// The settings one change sets (null: left as is).
class _Change {
  _Change({
    this.bpm,
    this.beatsPerBar,
    this.dotted,
    this.clicksPerBeat,
    this.countInBars,
    this.autoturnBeats,
    this.speed,
    this.pitch,
  });

  factory _Change.from(Map<String, Object?> m) {
    final speed = m['speed'];
    if (speed != null && speed is! num) {
      throw ToolError('speed must be a number');
    }
    final s = (speed as num?)?.toDouble();
    if (s != null && (s < _Track.minSpeed || s > _Track.maxSpeed)) {
      throw ToolError(
        'speed must be between ${_Track.minSpeed} and ${_Track.maxSpeed}',
      );
    }
    final beat = _beats.where((b) => b.$1 == m['beat']).firstOrNull;
    if (m['beat'] != null && beat == null) {
      throw ToolError('beat must be eighth or dotted_quarter');
    }
    return _Change(
      bpm: m.integer('bpm', min: _Metronome.minBpm, max: _Metronome.maxBpm),
      beatsPerBar: m.integer('beats_per_bar', min: 1, max: 16),
      dotted: beat?.$2,
      clicksPerBeat: m.integer('clicks_per_beat', min: 1, max: _mostClicks),
      countInBars: m.integer('count_in_bars', min: 0, max: 16),
      autoturnBeats: m.integer('autoturn_beats', min: 0, max: 999),
      speed: s,
      pitch: m.integer('pitch', min: _Track.minPitch, max: _Track.maxPitch),
    );
  }

  final int? bpm;
  final int? beatsPerBar;
  final bool? dotted;
  final int? clicksPerBeat;
  final int? countInBars;
  final int? autoturnBeats;
  final double? speed;
  final int? pitch;

  /// Changes the live settings of a score open in a reader (which save
  /// themselves).
  void applyTo(reader.PracticeTools t) {
    _set(t.metronome);
    if (speed case final v?) t.track.setSpeed(v);
    if (pitch case final v?) t.track.setPitch(v);
  }

  /// Changes [m]. The beat goes before the tempo: with only the beat, the
  /// music keeps its speed.
  void _set(_Metronome m) {
    if (beatsPerBar case final v?) m.setMeter(v);
    if (dotted case final v?) m.setDottedBeat(v);
    if (bpm case final v?) m.setBpm(v);
    if (clicksPerBeat case final v?) m.setSubdivision(v);
    if (countInBars case final v?) {
      m.setCountIn(on: v > 0, bars: v > 0 ? v : null);
    }
    if (autoturnBeats case final v?) {
      m.setAutoturn(on: v > 0, beats: v > 0 ? v : null);
    }
  }

  /// Something here is the metronome's.
  bool get _forMetronome => [
    bpm,
    beatsPerBar,
    dotted,
    clicksPerBeat,
    countInBars,
    autoturnBeats,
  ].any((v) => v != null);

  /// A score's saved practice settings [j] with this change made.
  Map<String, Object?> appliedTo(Map<String, Object?>? j) {
    final out = {...?j};
    if (_forMetronome) out['metronome'] = _withMetronome(j, _set);
    if (speed != null || pitch != null) {
      // The player's settings, and the copy sync carries with the track.
      for (final key in ['player', 'track']) {
        if (key == 'track' && out[key] == null) continue;
        final p = {...?(out[key] as Map?)?.cast<String, Object?>()};
        if (speed case final v?) p['speed'] = v;
        if (pitch case final v?) p['pitch'] = v;
        out[key] = p;
      }
    }
    return out;
  }
}
