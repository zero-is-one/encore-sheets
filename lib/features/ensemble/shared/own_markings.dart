import 'dart:convert';

import '../../reader/annotation/layers/annotation_layer.dart';

/// Keeping a player's own markings apart from the leader's on a score
/// shared for a session. Works on ink and marks as they are saved
/// (`ScoreInk.toJson`, `marksToJson`), comparing them with what the leader
/// sent.

/// The player's own layer on a shared score, above the leader's. A saved,
/// renamable name: kept in English.
const myLayerName = 'My markings';

typedef SharedInk = ({
  Map<String, Object?> ink,

  /// The layer ids the leader's ink is on.
  Set<int> leaderLayers,

  /// The layer the player's own ink starts on (null: no leader's ink, so
  /// the player's usual layers).
  int? myLayer,
});

/// The leader's [sent] ink (`ScoreLayers.toPackage`) for a shared score:
/// on layers of its own under new ids, so it never mixes with this
/// device's layers, below an empty one for the player.
SharedInk inkFromLeader(Map<String, Object?> sent) {
  final pages = {
    for (final e in sent.entries)
      if (int.tryParse(e.key) != null && e.value is List) e.key: _maps(e.value),
  };
  final used = {
    for (final items in pages.values)
      for (final i in items) i['l'] as int? ?? 0,
  };
  if (used.isEmpty) {
    return (ink: <String, Object?>{}, leaderLayers: <int>{}, myLayer: null);
  }
  final names = [
    ...AnnotationLayer.listFromJson(sent['layers']),
    ...AnnotationLayer.listFromJson(sent['shared']),
  ];
  final ids = <int, int>{};
  final layers = <AnnotationLayer>[];
  for (final l in names) {
    if (!used.contains(l.id) || ids.containsKey(l.id)) continue;
    final mine = l.copy();
    ids[l.id] = mine.id;
    layers.add(mine);
  }
  for (final id in used) {
    if (ids.containsKey(id)) continue;
    // Its layer wasn't named: shown all the same.
    final mine = AnnotationLayer('Leader');
    ids[id] = mine.id;
    layers.add(mine);
  }
  final my = AnnotationLayer(myLayerName);
  return (
    ink: {
      'layers': [my.toJson(), for (final l in layers) l.toJson()],
      for (final e in pages.entries)
        e.key: [
          for (final i in e.value) {...i, 'l': ids[i['l'] as int? ?? 0]},
        ],
    },
    leaderLayers: {for (final l in layers) l.id},
    myLayer: my.id,
  );
}

/// The player's own part of the ink [now] on a shared score that came with
/// [base]: what was added, with its layers. The leader's ink is left out,
/// also where the player moved or recolored it. Empty when there's none.
Map<String, Object?> ownInk(
  Map<String, Object?> now,
  Map<String, Object?> base, {
  required Set<int> leaderLayers,
  required int? myLayer,
}) {
  final out = <String, Object?>{};
  final used = <int>{};
  for (final e in now.entries) {
    if (int.tryParse(e.key) == null) continue;
    // What the leader sent for the page, less what's still as it came: a
    // changed item is one of these.
    final (:added, :missing) = _compare(_maps(e.value), _maps(base[e.key]));
    final changed = [for (final i in missing) _inkShape(i)];
    final mine = [
      for (final i in added)
        if (!leaderLayers.contains(i['l']) || !changed.remove(_inkShape(i)))
          if (leaderLayers.contains(i['l'])) {...i, 'l': myLayer} else i,
    ];
    if (mine.isEmpty) continue;
    out[e.key] = mine;
    used.addAll([for (final i in mine) i['l'] as int? ?? 0]);
  }
  if (out.isEmpty) return const {};
  final layers = [
    for (final l in _maps(now['layers']))
      if (used.contains(l['id'])) l,
  ];
  return {if (layers.isNotEmpty) 'layers': layers, ...out};
}

/// What [now] has that [base] hadn't, and what's gone from [base]: one of
/// [base]'s that was changed is in both.
({List<Map<String, Object?>> added, List<Map<String, Object?>> missing})
_compare(List<Map<String, Object?>> now, List<Map<String, Object?>> base) {
  final left = <String, List<Map<String, Object?>>>{};
  for (final m in base) {
    (left[jsonEncode(m)] ??= []).add(m);
  }
  final added = <Map<String, Object?>>[];
  for (final m in now) {
    final same = left[jsonEncode(m)];
    if (same == null || same.isEmpty) {
      added.add(m);
    } else {
      same.removeLast();
    }
  }
  return (added: added, missing: [for (final l in left.values) ...l]);
}

/// What stays the same of an item that is moved, resized or recolored.
String _inkShape(Map<String, Object?> i) =>
    '${i['k']}|${i['t']}|${(i['p'] as List?)?.length}|${i['f']}';

/// [ink] (as [inkFromLeader] made it) with the player's [own] ink from an
/// earlier session on top.
Map<String, Object?> withOwnInk(
  Map<String, Object?> ink,
  Map<String, Object?> own,
) {
  if (own.isEmpty) return ink;
  final pages = {
    for (final k in {...ink.keys, ...own.keys})
      if (int.tryParse(k) != null) k: [..._maps(ink[k]), ..._maps(own[k])],
  };
  final had = {for (final l in _maps(ink['layers'])) l['id']};
  final layers = [
    for (final l in _maps(own['layers']))
      if (!had.contains(l['id'])) l,
    ..._maps(ink['layers']),
  ];
  return {if (layers.isNotEmpty) 'layers': layers, ...pages};
}

const _markLists = ['bookmarks', 'links', 'buttons', 'pastes', 'cuts', 'notes'];
const _markMaps = [
  'zones',
  'crops',
  'angles',
  'splits',
  'zooms',
  'landscapeZooms',
];

/// What the player added or set in the marks [now] of a shared score that
/// came with [base]; one of the leader's that was moved isn't an addition.
Map<String, Object?> ownMarks(
  Map<String, Object?> now,
  Map<String, Object?> base,
) {
  final out = <String, Object?>{};
  for (final key in _markLists) {
    final (:added, :missing) = _compare(_maps(now[key]), _maps(base[key]));
    final changed = [for (final m in missing) _markShape(m)];
    final mine = [
      for (final m in added)
        if (!changed.remove(_markShape(m))) m,
    ];
    if (mine.isNotEmpty) out[key] = mine;
  }
  for (final key in _markMaps) {
    final was = (base[key] as Map?) ?? const {};
    final mine = {
      for (final e in ((now[key] as Map?) ?? const {}).entries)
        if (jsonEncode(was[e.key]) != jsonEncode(e.value))
          '${e.key}': e.value as Object?,
    };
    if (mine.isNotEmpty) out[key] = mine;
  }
  final stops = {...?(base['noStops'] as List?)};
  final mine = [
    for (final p in (now['noStops'] as List?) ?? const [])
      if (!stops.contains(p)) p,
  ];
  if (mine.isNotEmpty) out['noStops'] = mine;
  return out;
}

String _markShape(Map<String, Object?> m) => jsonEncode([
  for (final k in ['title', 'label', 'action', 'value', 'from', 'to', 'text'])
    m[k],
]);

/// The marks the leader [sent] with the player's [own] from an earlier
/// session: additions are added, settings of a page win.
Map<String, Object?> withOwnMarks(
  Map<String, Object?> sent,
  Map<String, Object?> own,
) => {
  ...sent,
  for (final key in _markLists)
    if (own[key] != null) key: [..._maps(sent[key]), ..._maps(own[key])],
  for (final key in _markMaps)
    if (own[key] case final Map<Object?, Object?> m)
      key: {...?(sent[key] as Map?), ...m},
  if (own['noStops'] case final List<Object?> l)
    'noStops': {...?(sent['noStops'] as List?), ...l}.toList(),
};

/// Whether [ink] and [marks] ([ownInk], [ownMarks]) hold something the
/// player put there, not only how a page was zoomed or where Reflow found
/// its systems.
bool hasOwnMarkings(Map<String, Object?> ink, Map<String, Object?> marks) =>
    ink.isNotEmpty ||
    _markLists.any(marks.containsKey) ||
    ['crops', 'angles', 'splits', 'noStops'].any(marks.containsKey);

/// The leader's marks as a shared score keeps them: a bookmark here makes
/// no item in this library, and a button that opens another score has none
/// set, as the leader's number for it is some other score here.
Map<String, Object?> marksFromLeader(Map<String, Object?> sent) => {
  ...sent,
  'bookmarks': [
    for (final b in _maps(sent['bookmarks']))
      {...b, 'ownItem': false}..remove('item'),
  ],
  'buttons': [
    for (final b in _maps(sent['buttons']))
      if (b['action'] == 'openScore') {...b, 'value': ''} else b,
  ],
};

List<Map<String, Object?>> _maps(Object? list) => [
  for (final m in (list as List?) ?? const [])
    if (m is Map) m.cast<String, Object?>(),
];
