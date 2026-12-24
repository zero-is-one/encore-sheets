/// A passage kept to loop again: from [a] to [b] in the audio that begins
/// it (the first of [keys], in its own time). [keys] are what sounded in
/// it: all at once, or following each other when [inOrder].
class SavedLoop {
  SavedLoop({
    required this.name,
    required this.keys,
    required this.inOrder,
    required this.a,
    required this.b,
  });

  /// Null for one that makes no sense.
  static SavedLoop? fromJson(
    Map<String, Object?> j,
    String Function(String) key,
  ) {
    final keys = [for (final k in (j['keys'] as List?) ?? const []) key('$k')];
    final (a, b) = (j['a'] as int? ?? 0, j['b'] as int? ?? 0);
    if (keys.isEmpty || b <= a) return null;
    return SavedLoop(
      name: j['name'] as String? ?? '',
      keys: keys,
      inOrder: j['inOrder'] as bool? ?? false,
      a: Duration(milliseconds: a),
      b: Duration(milliseconds: b),
    );
  }

  String name;
  final List<String> keys;
  final bool inOrder;
  final Duration a;
  final Duration b;

  Map<String, Object?> toJson() => {
    'name': name,
    'keys': keys,
    if (inOrder) 'inOrder': true,
    'a': a.inMilliseconds,
    'b': b.inMilliseconds,
  };
}
