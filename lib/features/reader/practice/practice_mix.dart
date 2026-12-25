import 'practice_tools.dart';

/// How a score's audio is mixed, as saved with it: what's ticked, together
/// or in order, how loud, and the loops kept. This device's own: sync
/// carries only the first library audio's settings (see `PracticeStore`).
abstract final class PracticeMix {
  static Map<String, Object?> toJson(ScoreAudio a) {
    final p = a.player;
    final keys = [
      for (final s in a.sources) s.key,
      for (final take in a.takes)
        if (a.awayTakes.contains(take.path)) ScoreAudio.takeKey(take),
    ];
    return {
      // What an import from another app sets, too.
      'current': a.current?.key,
      'on': [for (final s in a.playing) s.key],
      if (a.inOrder) 'inOrder': true,
      if (a.order.isNotEmpty) 'order': [...a.order.where(keys.contains)],
      if (a.volumes.isNotEmpty)
        'volumes': {
          for (final MapEntry(:key, :value) in a.volumes.entries)
            if (keys.contains(key)) key: value,
        },
      if (a.starts.isNotEmpty)
        'starts': {
          for (final MapEntry(:key, :value) in a.starts.entries)
            if (keys.contains(key)) key: value.inMilliseconds,
        },
      if (a.loops.isNotEmpty)
        'loops': [
          for (final l in a.loops)
            if (l.keys.every(keys.contains)) l.toJson(),
        ],
      if (p.rest > Duration.zero) 'rest': p.rest.inMilliseconds,
      if (p.ramp > 0) 'ramp': p.ramp,
      if (p.loopA case final l?) 'loopA': l.inMilliseconds,
      if (p.loopB case final l?) 'loopB': l.inMilliseconds,
    };
  }

  /// The saved [player] section with [r] back in it, as `putBack` does to
  /// an open score's.
  static Map<String, Object?> withTake(
    Map<String, Object?> player,
    RemovedTake r,
  ) {
    List<String> list(String key) =>
        ((player[key] as List?) ?? const []).cast<String>();
    final order = r.orderedIn(list('order'));
    final current = player['current'];
    return {
      ...player,
      if (r.volume case final v?)
        'volumes': {...?(player['volumes'] as Map?), r.key: v},
      if (r.start case final s?)
        'starts': {...?(player['starts'] as Map?), r.key: s.inMilliseconds},
      if (r.loops.isNotEmpty)
        'loops': [
          ...?(player['loops'] as List?),
          for (final l in r.loops) l.toJson(),
        ],
      if (order.isNotEmpty) 'order': order,
      if (r.played) ...{
        'current': current == null || current == r.instead ? r.key : current,
        'on': [
          for (final k in list('on'))
            if (k != r.instead) k,
          r.key,
        ],
      },
    };
  }

  /// Takes in a [player] section. What was ticked then is returned, though
  /// only what's here is ticked now; null if nothing was saved.
  static Set<String>? restore(Map<String, Object?>? player, ScoreAudio a) {
    if (player == null) return null;
    Map<String, Object?> map(String key) =>
        (player[key] as Map?)?.cast<String, Object?>() ?? const {};
    List<Object?> list(String key) => (player[key] as List?) ?? const [];

    for (final MapEntry(:key, :value) in map('volumes').entries) {
      if (value case final num v) {
        a.volumes[a.keyNow(key)] = v.toDouble().clamp(0, 1);
      }
    }
    for (final MapEntry(:key, :value) in map('starts').entries) {
      if (value case final int ms) {
        a.starts[a.keyNow(key)] = Duration(milliseconds: ms);
      }
    }
    for (final l in list('loops')) {
      final loop = SavedLoop.fromJson((l as Map).cast(), a.keyNow);
      if (loop != null) a.loops.add(loop);
    }
    a.order.addAll([for (final k in list('order')) a.keyNow('$k')]);
    a.player
      ..rest = Duration(milliseconds: player['rest'] as int? ?? 0)
      ..ramp = ((player['ramp'] as num?)?.toDouble() ?? 0).clamp(
        0,
        AudioTrack.maxRamp,
      );

    final current = player['current'] as String?;
    var on = {for (final k in list('on')) '$k'};
    // Another app's import put its own audio there since, or it's from
    // before several could play.
    if (current != null && !on.contains(current)) on = {current};
    if (on.isEmpty) return null;
    on = {for (final k in on) a.keyNow(k)};
    // One volume for whatever played, once.
    if (player['volume'] case final num v when v < 1) {
      a.volumes[on.first] = v.toDouble().clamp(0, 1);
    }
    a.setInOrder(player['inOrder'] as bool? ?? false);
    a.ticked.addAll(on.intersection({for (final s in a.sources) s.key}));
    return on;
  }
}
