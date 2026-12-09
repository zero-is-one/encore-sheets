import '../values/value_match.dart';

/// A named, colored group of tags in a library, like "Instrument" holding
/// Piano and Violin. Scores keep plain tags: a group only says which of
/// them belong together, and each group gets its own section in Filters.
/// A tag is in one group at most (matched ignoring case and accents).
class TagGroup {
  factory TagGroup.fromJson(Map<String, Object?> j) => TagGroup(
    uid: j['uid'] as String? ?? '',
    name: j['name'] as String? ?? '',
    color: j['color'] as int? ?? 0,
    tags: [...?(j['tags'] as List?)?.cast<String>()],
  );

  const TagGroup({
    required this.uid,
    required this.name,
    this.color = 0,
    this.tags = const [],
  });

  /// Permanent id, the same on every synced device.
  final String uid;
  final String name;

  /// Index into [tagGroupColors] (wraps).
  final int color;

  /// The tags in this group, as first spelled.
  final List<String> tags;

  /// Whether [tag] is in this group.
  bool has(String tag) => tags.any((t) => sameValue(t, tag));

  TagGroup copyWith({String? name, int? color, List<String>? tags}) => TagGroup(
    uid: uid,
    name: name ?? this.name,
    color: color ?? this.color,
    tags: tags ?? this.tags,
  );

  Map<String, Object?> toJson() => {
    'uid': uid,
    'name': name,
    'color': color,
    'tags': tags,
  };
}

/// [json] (a list of [TagGroup.toJson]) as groups.
List<TagGroup> tagGroupsFromJson(Object? json) => [
  for (final g in (json as List?) ?? const [])
    TagGroup.fromJson((g as Map).cast()),
];
