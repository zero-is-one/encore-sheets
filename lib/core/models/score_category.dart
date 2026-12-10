import '../values/value_match.dart';

/// A category a library sorts its scores by, like "Instrument" with the
/// values Piano, Violin and Tuba. Each score picks its values
/// ([Score.categories]), and each category gets its own section in
/// Filters. Values are matched ignoring case and accents.
class ScoreCategory {
  factory ScoreCategory.fromJson(Map<String, Object?> j) => ScoreCategory(
    uid: j['uid'] as String? ?? '',
    name: j['name'] as String? ?? '',
    color: j['color'] as int? ?? 0,
    single: j['single'] as bool? ?? false,
    values: [...?(j['values'] as List?)?.cast<String>()],
  );

  const ScoreCategory({
    required this.uid,
    required this.name,
    this.color = 0,
    this.single = false,
    this.values = const [],
  });

  /// Permanent id, the same on every synced device.
  final String uid;
  final String name;

  /// Index into [categoryColors] (wraps).
  final int color;

  /// A score has one value of this category at most (else several).
  final bool single;

  /// Its values, in the order Filters and Metadata show them.
  final List<String> values;

  /// This category's spelling of [value], or null if it hasn't one.
  String? valueLike(String value) =>
      values.where((v) => sameValue(v, value)).firstOrNull;

  ScoreCategory copyWith({
    String? name,
    int? color,
    bool? single,
    List<String>? values,
  }) => ScoreCategory(
    uid: uid,
    name: name ?? this.name,
    color: color ?? this.color,
    single: single ?? this.single,
    values: values ?? this.values,
  );

  Map<String, Object?> toJson() => {
    'uid': uid,
    'name': name,
    'color': color,
    if (single) 'single': true,
    'values': values,
  };
}

/// [json] (a list of [ScoreCategory.toJson]) as categories.
List<ScoreCategory> categoriesFromJson(Object? json) => [
  for (final c in (json as List?) ?? const [])
    ScoreCategory.fromJson((c as Map).cast()),
];
