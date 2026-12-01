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
  );

  const MusicLibrary({required this.uid, required this.name, this.updatedAt});

  /// Permanent id, the same on every synced device.
  final String uid;
  final String name;

  /// When it was last renamed or made (null: never since sync began).
  final DateTime? updatedAt;

  MusicLibrary copyWith({String? name, DateTime? updatedAt}) => MusicLibrary(
    uid: uid,
    name: name ?? this.name,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toJson() => {
    'uid': uid,
    'name': name,
    'updatedAt': updatedAt?.toIso8601String(),
  };
}
