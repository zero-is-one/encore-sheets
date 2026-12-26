import 'dart:convert';

import 'package:flutter/widgets.dart' show StringCharacters;

import '../model/snapshot.dart';

/// What a sync folder holds:
///
/// - `encore-sync.json`: the format, its version, and which device wrote
///   last and when;
/// - `library.json`: the library ([Snapshot]) and the index of its files
///   ([FolderIndex]), written in one go, only if no other device wrote it
///   since it was read, and an id for each of its last writes ([writes]);
/// - the scores' files, named after them: `scores/<title> (<id>).pdf`,
///   `audio/<title> (<id>).<ext>`; and the blank papers',
///   `papers/<name> (<id>).pdf`.
abstract final class CloudFolder {
  static const manifest = 'encore-sync.json';
  static const library = 'library.json';
  static const format = 'encore-sync-folder';

  /// The key in [library] of the PDFs the folder lost (`LostFiles`). Apps
  /// from before these drop them.
  static const lost = 'lost';

  /// Files sync writes itself, never imported or deleted as scores' files.
  static const own = {manifest, library};

  /// Where a file goes: [kind] "scores", "audio" or "papers", named after
  /// [title] and the start of [uid].
  static String pathFor(String kind, String title, String uid, String ext) {
    final safe = title
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final name = safe.isEmpty ? 'Untitled' : safe;
    final short = uid.replaceAll('-', '');
    final id = short.length > 8 ? short.substring(0, 8) : short;
    final end = ' ($id)${ext.isEmpty ? '' : '.$ext'}';
    final cut = _cut(name, _maxBytes - _besideBytes - utf8.encode(end).length);
    return '$kind/$cut$end';
  }

  /// The longest file name that every service takes, in bytes: Nextcloud's,
  /// others take 255.
  static const _maxBytes = 250;

  /// What [beside] adds to a name.
  static const _besideBytes = 10;

  /// The start of [name], in whole characters: at most 80 letters, and
  /// [bytes] long.
  static String _cut(String name, int bytes) {
    final out = StringBuffer();
    var size = 0;
    for (final c in name.characters) {
      size += utf8.encode(c).length;
      if (out.length + c.length > 80 || size > bytes) break;
      out.write(c);
    }
    return out.isEmpty ? 'Untitled' : '$out'.trim();
  }

  /// Where the file [hash] is until the library with it is written; it then
  /// gets its place [path]:
  /// `scores/<title> (<id>) ~<hash>.pdf`.
  static String beside(String path, String hash) {
    final tag = ' ~${hash.length > 8 ? hash.substring(0, 8) : hash}';
    final dot = path.lastIndexOf('.');
    return dot <= path.lastIndexOf(')')
        ? '$path$tag'
        : '${path.substring(0, dot)}$tag${path.substring(dot)}';
  }

  static final _named = RegExp(
    r'^(scores|audio|papers)/[^/]* \([0-9a-f]{8}\)(\.[^./]*)?$',
  );

  /// Whether [path] is one [pathFor] made: not dropped in by hand either.
  static bool isNamed(String path) => _named.hasMatch(path);

  static final _beside = RegExp(r'\([^()]*\) ~[0-9a-f]{8}(\.[^./]*)?$');

  /// Whether [path] is one [beside] made. A sync that stopped may leave it
  /// out of the index, but it wasn't dropped in by hand.
  static bool isBeside(String path) => _beside.hasMatch(path);
}

/// One file in the folder: where it is and what the service last said
/// about it.
class IndexEntry {
  const IndexEntry({
    required this.path,
    required this.size,
    this.rev = '',
    this.modified,
    this.source = false,
  });

  factory IndexEntry.fromJson(Map<String, Object?> j) => IndexEntry(
    path: j['p'] as String? ?? '',
    size: j['s'] as int? ?? 0,
    rev: j['r'] as String? ?? '',
    modified: DateTime.tryParse(j['m'] as String? ?? ''),
    source: j['i'] == true,
  );

  final String path;
  final int size;
  final String rev;
  final DateTime? modified;

  /// A file dropped into the folder by hand and imported as a score: it
  /// stays where it is and is never imported again.
  final bool source;

  Map<String, Object?> toJson() => {
    'p': path,
    's': size,
    if (rev.isNotEmpty) 'r': rev,
    if (modified case final m?) 'm': m.toUtc().toIso8601String(),
    if (source) 'i': true,
  };
}

/// The folder's files by content hash, so comparing never downloads them.
class FolderIndex {
  FolderIndex([Map<String, IndexEntry>? files]) : files = files ?? {};

  factory FolderIndex.fromJson(Map<String, Object?> j) => FolderIndex({
    for (final e in j.entries)
      e.key: IndexEntry.fromJson((e.value! as Map).cast()),
  });

  final Map<String, IndexEntry> files;

  /// The hash of the file at [path], if indexed.
  String? hashAt(String path) =>
      files.entries.where((e) => e.value.path == path).firstOrNull?.key;

  Map<String, Object?> toJson() => {
    for (final e in files.entries) e.key: e.value.toJson(),
  };
}
