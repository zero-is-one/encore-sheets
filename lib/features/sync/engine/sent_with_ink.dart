import '../../reader/annotation/stamps/carried_images.dart'
    show carriedImagePrefix;

/// Sync ids of the custom stamps and pictures placed in annotation [data].
Set<String> stampIdsIn(Object? data) {
  final out = <String>{};
  void walk(Object? v) {
    switch (v) {
      case final Map<Object?, Object?> m:
        if (m['k'] == 'stamp' && m['t'] is String) {
          final t = m['t']! as String;
          if (t.startsWith(syncStampPrefix) ||
              t.startsWith(carriedImagePrefix)) {
            out.add(t);
          }
        }
        m.values.forEach(walk);
      case final List<Object?> l:
        l.forEach(walk);
    }
  }

  walk(data);
  return out;
}

/// Ids of the layers the ink in annotation [data] is on that aren't the
/// score's own.
Set<String> sharedLayerIdsIn(Object? data) {
  if (data is! Map) return {};
  return {
    for (final MapEntry(:key, :value) in data.entries)
      if (int.tryParse('$key') != null && value is List)
        for (final i in value)
          if (i is Map) '${i['l'] ?? 0}',
  }..removeAll([
    for (final l in (data['layers'] as List?) ?? const [])
      if (l is Map) '${l['id']}',
  ]);
}

/// How annotations sent between devices name a custom stamp: by its
/// content, so the same stamp has the same name everywhere.
const syncStampPrefix = 'cs-';
