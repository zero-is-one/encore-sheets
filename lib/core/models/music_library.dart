import 'score_category.dart';

/// A library: a separate collection of scores and setlists, such as one
/// per band or ensemble. A score can belong to several ([Score.libraries]);
/// a setlist, and so its folder, to one ([Setlist.library]). Choosing one
/// limits the app's menus and search to it; "All Libraries" shows
/// everything.
class MusicLibrary {
  factory MusicLibrary.fromJson(Map<String, Object?> j) => MusicLibrary(
    uid: j['uid']! as String,
    name: j['name'] as String? ?? '',
    updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? ''),
    categories: categoriesFromJson(j['categories']),
  );

  const MusicLibrary({
    required this.uid,
    required this.name,
    this.updatedAt,
    this.categories = const [],
  });

  /// The library every collection starts with, "My library". Its uid is
  /// the same on every device, so two devices' first libraries sync as
  /// one.
  static const starter = MusicLibrary(uid: starterUid, name: '');
  static const starterUid = 'my-library';

  /// Permanent id, the same on every synced device.
  final String uid;

  /// Empty for [starter] until it's renamed: the app shows "My library"
  /// in its own language.
  final String name;

  /// When it was last renamed, made or had its categories changed (null:
  /// never since sync began).
  final DateTime? updatedAt;

  /// The categories its scores are sorted by, in the order Filters shows
  /// them.
  final List<ScoreCategory> categories;

  MusicLibrary copyWith({
    String? name,
    DateTime? updatedAt,
    List<ScoreCategory>? categories,
  }) => MusicLibrary(
    uid: uid,
    name: name ?? this.name,
    updatedAt: updatedAt ?? this.updatedAt,
    categories: categories ?? this.categories,
  );

  Map<String, Object?> toJson() => {
    'uid': uid,
    'name': name,
    'updatedAt': updatedAt?.toIso8601String(),
    if (categories.isNotEmpty)
      'categories': [for (final c in categories) c.toJson()],
  };
}
