import 'package:flutter/foundation.dart';

import 'reader_models.dart';
import 'settings/prefs_json.dart';

/// The rows of the Display card, each of which a score can take over from
/// the defaults on its own.
enum DisplayPart {
  view,
  fit,
  turnBy,
  paper;

  /// Copies this part's settings from [from] into [to].
  void copy(DisplayOptions from, DisplayOptions to) {
    switch (this) {
      case view:
        to
          ..twoUp = from.twoUp
          ..continuous = from.continuous
          ..reflow = from.reflow
          ..reflowFrom = from.reflowFrom;
      case fit:
        to
          ..fit = from.fit
          ..reflowZoom = from.reflowZoom;
      case turnBy:
        to
          ..turnBy = from.turnBy
          ..reflowScroll = from.reflowScroll;
      case paper:
        to.paper = from.paper;
    }
  }

  /// This part is set the same in [a] and [b].
  bool same(DisplayOptions a, DisplayOptions b) => switch (this) {
    view =>
      a.twoUp == b.twoUp &&
          a.continuous == b.continuous &&
          a.reflow == b.reflow &&
          a.reflowFrom == b.reflowFrom,
    fit => a.fit == b.fit && a.reflowZoom == b.reflowZoom,
    turnBy => a.turnBy == b.turnBy && a.reflowScroll == b.reflowScroll,
    paper => a.paper == b.paper,
  };
}

/// Auto-advance timing, which no score overrides.
void _copyTiming(DisplayOptions from, DisplayOptions to) => to
  ..reflowSpeed = from.reflowSpeed
  ..pageSeconds = from.pageSeconds
  ..scrollSeconds = from.scrollSeconds
  ..scrollMove = from.scrollMove
  ..scrollNext = from.scrollNext;

/// Sets every option of [to] as in [from].
void assignDisplay(DisplayOptions to, DisplayOptions from) {
  for (final p in DisplayPart.values) {
    p.copy(from, to);
  }
  _copyTiming(from, to);
}

bool _sameTiming(DisplayOptions a, DisplayOptions b) =>
    a.reflowSpeed == b.reflowSpeed &&
    a.pageSeconds == b.pageSeconds &&
    a.scrollSeconds == b.scrollSeconds &&
    a.scrollMove == b.scrollMove &&
    a.scrollNext == b.scrollNext;

/// One score's own display options: a whole set ([values]) of which only
/// the [parts] it overrides are its own. The rest follow the defaults both
/// ways: a default changed elsewhere shows here, and a change made here
/// (the reflow bar's zoom, auto-advance speed) goes to the defaults.
class ScoreDisplay {
  ScoreDisplay(DisplayOptions defaults, {Set<DisplayPart>? parts})
    : values = defaults.copy(),
      parts = parts ?? {},
      _synced = defaults.copy();

  /// The options the reader uses for this score.
  final DisplayOptions values;

  /// The parts this score sets for itself.
  final Set<DisplayPart> parts;

  /// [values] as of the last [resolve], to tell which side changed since.
  DisplayOptions _synced;

  /// [values], with the parts it doesn't override matched to [defaults].
  DisplayOptions resolve(DisplayOptions defaults) {
    for (final p in DisplayPart.values) {
      if (parts.contains(p)) continue;
      if (p.same(values, _synced)) {
        p.copy(defaults, values);
      } else {
        p.copy(values, defaults);
      }
    }
    if (_sameTiming(values, _synced)) {
      _copyTiming(defaults, values);
    } else {
      _copyTiming(values, defaults);
    }
    _synced = values.copy();
    return values;
  }

  /// After a change on this score's card: a part is this score's own when
  /// it now differs from [defaults], and follows them again when it
  /// matches.
  void changed(DisplayOptions defaults) {
    for (final p in DisplayPart.values) {
      if (p.same(values, defaults)) {
        parts.remove(p);
      } else {
        parts.add(p);
      }
    }
    _synced = values.copy();
  }

  /// Puts [part] back on [defaults].
  void useDefault(DisplayPart part, DisplayOptions defaults) {
    part.copy(defaults, values);
    parts.remove(part);
    _synced = values.copy();
  }

  Map<String, Object?> toJson() => {
    'parts': [for (final p in parts) p.name],
    'values': displayToJson(values),
  };

  static ScoreDisplay fromJson(Map<String, Object?> j) {
    final values = displayFromJson(((j['values'] as Map?) ?? const {}).cast());
    return ScoreDisplay(
      values,
      parts: {
        for (final n in (j['parts'] as List?) ?? const [])
          ?DisplayPart.values.asNameMap()[n],
      },
    );
  }
}

/// Scores with display options of their own, by score id. Saved with the
/// preferences; a score whose override sets nothing is dropped.
abstract final class ScoreDisplays {
  static final Map<int, ScoreDisplay> byScore = {};

  /// Where a score window hands a change made on its Display card, for the
  /// main app to save (`ScoreWindowLink`), with the score's id; null in the
  /// main app.
  static void Function(int id)? relay;

  /// Counts display options changed from outside this reader (another
  /// window's Display card): readers listen, to show them.
  static final received = ValueNotifier(0);

  /// Sets a library's defaults ([into]) to [defaults], and score [id]'s own
  /// options to [own] (null: none), keeping the objects open cards hold.
  static void take(
    int id,
    ScoreDisplay? own, {
    required DisplayOptions into,
    required DisplayOptions defaults,
  }) {
    assignDisplay(into, defaults);
    own == null ? stop(id) : byScore[id] = own;
    received.value++;
  }

  /// The options score [id] is read with: its own, or the defaults.
  static DisplayOptions of(int id) {
    final own = byScore[id];
    return own == null
        ? DisplayOptions.shared
        : own.resolve(DisplayOptions.shared);
  }

  /// Score [id] starts its own options, as a copy of [defaults].
  static ScoreDisplay start(int id, DisplayOptions defaults) =>
      byScore[id] ??= ScoreDisplay(defaults);

  /// Score [id] goes back to the defaults.
  static void stop(int id) => byScore.remove(id);

  /// Drops score [id]'s override if it no longer sets anything.
  static void tidy(int id) {
    if (byScore[id]?.parts.isEmpty ?? false) byScore.remove(id);
  }

  static Map<String, Object?> toJson() => {
    for (final e in byScore.entries)
      if (e.value.parts.isNotEmpty) '${e.key}': e.value.toJson(),
  };

  static void fromJson(Map<String, Object?> j) {
    byScore.clear();
    for (final e in j.entries) {
      final id = int.tryParse(e.key);
      if (id == null || e.value is! Map) continue;
      final own = ScoreDisplay.fromJson((e.value! as Map).cast());
      if (own.parts.isNotEmpty) byScore[id] = own;
    }
  }
}
