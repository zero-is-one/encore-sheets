import 'canonical.dart';

/// A score's annotations as sync sends them, taken apart: a list of marks
/// per page (`"0"`, `"1"`…) and the score's own layers (`layers`).

/// The key of the score's own layers, in annotation data and beside the
/// pages in [inkKeysOf].
const inkLayersKey = 'layers';

/// The pages with marks on them in annotation [data], by page ("0").
Map<String, List<Object?>> inkPagesOf(Object? data) => {
  if (data is Map)
    for (final MapEntry(:key, :value) in data.entries)
      if (int.tryParse('$key') != null && value is List && value.isNotEmpty)
        '$key': value.cast<Object?>(),
};

/// The score's own layers in annotation [data], top first.
List<Map<String, Object?>> inkLayersOf(Object? data) => [
  if (data is Map)
    for (final l in (data[inkLayersKey] as List?) ?? const [])
      if (l is Map) l.cast<String, Object?>(),
];

/// A short fingerprint of each page with marks, and of the score's own
/// layers ([inkLayersKey]) when it has any. A page that isn't there is
/// empty.
Map<String, String> inkKeysOf(Object? data) {
  final layers = inkLayersOf(data);
  return {
    for (final e in inkPagesOf(data).entries)
      e.key: shortKey(contentKey(e.value)),
    if (layers.isNotEmpty) inkLayersKey: shortKey(contentKey(layers)),
  };
}

/// What each of [items] is, whatever layer it's on.
Set<String> marksOf(Iterable<Object?> items) => {
  for (final i in items) markOf(i),
};

/// What mark [item] is, whatever layer it's on.
String markOf(Object? item) =>
    contentKey(item is Map ? ({...item}..remove('l')) : item);
