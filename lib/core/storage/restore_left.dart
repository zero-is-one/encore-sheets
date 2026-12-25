import 'dart:convert';
import 'dart:io';

import 'recovery_plan.dart';

/// What a restore still has to do (`backup-restore.json`, see `RestoreList`)
/// when a recovery puts another library in place of the one it was for:
/// only what is for a score that is the same one there still holds, and the
/// audio its scores share.
abstract final class RestoreLeft {
  static File _file(String root) =>
      File('${Directory(root).parent.path}/backup-restore.json');

  /// `RestoreSwap.marker`.
  static File _marker(String root) => File('$root/restore.token');

  /// The list for the library in the folder [root]; null when there's none.
  static Map<String, Object?>? read(String root) {
    try {
      final f = _file(root);
      final marker = _marker(root);
      final token = marker.existsSync() ? marker.readAsStringSync() : null;
      var j = f.existsSync() ? jsonDecode(f.readAsStringSync()) as Map : null;
      // Its library never came: what the one before it had to do.
      while (j?['swapping'] is String && j!['swapping'] != token) {
        j = j['was'] as Map?;
      }
      return j?.cast();
    } on Object {
      return null;
    }
  }

  /// The part of [list] that holds for the library [copy] in place of
  /// [known]; null for nothing. The PDFs in [brought] come with the copy;
  /// [audio] are the files its audio library lists.
  static Map<String, Object?>? forCopy(
    Map<String, Object?>? list, {
    required Iterable<KnownScore> known,
    required Iterable<KnownScore> copy,
    required Set<String> brought,
    Set<String> audio = const {},
  }) {
    if (list == null) return null;
    final left = [
      ...((list['left'] as List?) ?? const []).cast<Map<Object?, Object?>>(),
    ];
    final coming = {for (final f in left) f['p']};
    final renamed = ((list['renamed'] as Map?) ?? const {})
        .cast<String, String>();
    final files = <String>{};
    final names = <String, String>{};
    final folders = <String>[];
    final inCopy = RecoveryPlan.finder(copy);
    for (final s in known) {
      final there = inCopy(s);
      if (there == null) continue;
      if (there.id == s.id) folders.add('audio/${s.id}/');
      final (from, to) = (s.file, there.file);
      if (from == null || to == null || brought.contains(to)) continue;
      final name = renamed[from] ?? from;
      if ((renamed[to] ?? to) != name || !coming.contains(name)) continue;
      files.add(name);
      if (to != name) names[to] = name;
    }
    final keep = [
      for (final f in left)
        if (f['p'] case final String path
            when files.contains(path) ||
                audio.contains(path) ||
                folders.any(path.startsWith))
          f,
    ];
    if (keep.isEmpty) return null;
    return {
      'from': ?list['from'],
      'files': list['files'],
      'bytes': list['bytes'],
      'left': keep,
      // The replaced library's, under the name of one that's to come.
      'stale': [
        for (final f in [
          ...?(list['stale'] as List?),
          ...?(list['going'] as List?),
        ].cast<Map<Object?, Object?>>())
          if (files.contains(f['p']) || names.containsKey(f['p'])) f,
      ],
      if (names.isNotEmpty) 'renamed': names,
    };
  }

  /// Makes [list] what's left to do for the library in the folder [root].
  static void write(String root, Map<String, Object?>? list) {
    final f = _file(root);
    if (list != null) {
      File('${f.path}.tmp')
        ..writeAsStringSync(jsonEncode(list), flush: true)
        ..renameSync(f.path);
    }
    for (final old in [if (list == null) f, _marker(root)]) {
      if (old.existsSync()) old.deleteSync();
    }
  }
}
