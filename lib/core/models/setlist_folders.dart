import 'setlist.dart';

// A setlist's folder ([Setlist.folder]) is a path, its names joined with
// [folderSeparator]: "Weddings › 2027" is the folder 2027 inside Weddings.

/// Between the names of a folder path.
const folderSeparator = ' › ';

/// The names in [path], outermost first; empty for no folder.
List<String> folderParts(String path) => [
  for (final p in path.split('›'))
    if (p.trim().isNotEmpty) p.trim(),
];

/// [path] as it's compared and kept: names trimmed, one separator between.
String cleanFolder(String path) => folderParts(path).join(folderSeparator);

/// [name], typed for one folder, without what would split it in two.
String cleanFolderName(String name) =>
    name.replaceAll('›', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// The folder called [name] in folder [parent] ('' for the top level).
String folderIn(String parent, String name) =>
    parent.isEmpty ? name : '$parent$folderSeparator$name';

/// The last name in [path].
String folderName(String path) => folderParts(path).lastOrNull ?? '';

/// The folder [path] is in; '' at the top level.
String folderParent(String path) {
  final parts = folderParts(path);
  return parts.isEmpty
      ? ''
      : parts.sublist(0, parts.length - 1).join(folderSeparator);
}

/// Whether [path] is [folder] or somewhere inside it.
bool folderHolds(String folder, String path) =>
    path == folder || path.startsWith('$folder$folderSeparator');

/// [path] once folder [from] has become [to]; unchanged outside [from].
String folderMoved(String path, String from, String to) {
  if (!folderHolds(from, path)) return path;
  return cleanFolder('$to$folderSeparator${path.substring(from.length)}');
}

/// What a library keeps about its setlists' folders besides the setlists'
/// own paths: the folders themselves (so an empty one stays) and the
/// user's own order ("My order"). It has its own date, so sync settles it
/// apart from the library's name and categories.
class SetlistFolders {
  const SetlistFolders({
    this.kept = const {},
    this.places = const {},
    this.updatedAt,
  });

  factory SetlistFolders.fromJson(Object? json) {
    if (json is! Map) return none;
    return SetlistFolders(
      kept: {...?(json['kept'] as List?)?.cast<String>()},
      places: {
        for (final e in ((json['places'] as Map?) ?? const {}).entries)
          if (e.value case final num n) '${e.key}': n.toDouble(),
      },
      updatedAt: DateTime.tryParse(json['at'] as String? ?? ''),
    );
  }

  static const none = SetlistFolders();

  /// Folder paths.
  final Set<String> kept;

  /// Each arranged folder's and setlist's place among those in the same
  /// folder, by [SetlistNode.key]. One without a place comes after those
  /// with one.
  final Map<String, double> places;
  final DateTime? updatedAt;

  bool get isEmpty => kept.isEmpty && places.isEmpty && updatedAt == null;

  Map<String, Object?> toJson() => {
    'kept': [...kept]..sort(),
    'places': places,
    'at': updatedAt?.toIso8601String(),
  };
}

/// A folder or a setlist in the Setlists list.
sealed class SetlistNode {
  const SetlistNode();

  /// Its name in [SetlistFolders.places].
  String get key;
  String get name;

  static String folderKey(String path) => 'f:$path';
  static String setlistKey(String uid) => 's:$uid';
}

class SetlistLeaf extends SetlistNode {
  const SetlistLeaf(this.setlist);

  final Setlist setlist;

  @override
  String get key => SetlistNode.setlistKey(setlist.uid);
  @override
  String get name => setlist.name;
}

class SetlistFolder extends SetlistNode {
  SetlistFolder(this.path);

  /// '' for the top level.
  final String path;

  /// The folders and setlists right inside it, in no order.
  final List<SetlistNode> children = [];

  @override
  String get key => SetlistNode.folderKey(path);
  @override
  String get name => folderName(path);

  /// The setlists in it and in the folders inside it.
  int get count =>
      children.fold(0, (n, c) => n + (c is SetlistFolder ? c.count : 1));

  /// The paths of the folders inside it, at any depth.
  List<String> get folders => [
    for (final c in children.whereType<SetlistFolder>()) ...[
      c.path,
      ...c.folders,
    ],
  ];

  /// The folder at [at] in this one or further in.
  SetlistFolder? find(String at) {
    if (at == path) return this;
    for (final c in children.whereType<SetlistFolder>()) {
      if (folderHolds(c.path, at)) return c.find(at);
    }
    return null;
  }
}

/// [setlists] in their folders, with the folders [kept] too (empty or
/// not): the top level.
SetlistFolder setlistTree(
  Iterable<Setlist> setlists, {
  Iterable<String> kept = const [],
}) {
  final folders = {'': SetlistFolder('')};
  SetlistFolder at(String path) =>
      folders[path] ??
      () {
        final folder = folders[path] = SetlistFolder(path);
        at(folderParent(path)).children.add(folder);
        return folder;
      }();
  for (final path in kept) {
    at(cleanFolder(path));
  }
  for (final l in setlists) {
    at(cleanFolder(l.folder)).children.add(SetlistLeaf(l));
  }
  return folders['']!;
}
