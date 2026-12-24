import 'dart:io';

import '../models/score.dart';
import '../storage/app_storage.dart';
import 'file_hash.dart';

/// The permanent ids of a PDF's pages, which sync knows them by: a page
/// keeps its id when others are inserted before it, or it's moved.
///
/// Until its pages are changed, a PDF's are made from its content, so two
/// devices with the same file have the same ids. After that they're kept in
/// `pages/<score>`.
abstract final class PageIds {
  static String _doc(int id) => 'pages/$id';

  /// The ids of a PDF with content [hash] as it came.
  static List<String> of(String hash, int pages) {
    final start = hash.length > 10 ? hash.substring(0, 10) : hash;
    return [for (var i = 0; i < pages; i++) '$start.$i'];
  }

  /// The ids [doc] (`pages/<score>`) keeps, for a PDF of [pages] pages;
  /// null when it has those it came with.
  static List<String>? read(Map<String, Object?>? doc, int pages) {
    final ids = (doc?['ids'] as List?)?.whereType<String>().toList();
    return ids != null && ids.length == pages && {...ids}.length == pages
        ? ids
        : null;
  }

  static List<String>? kept(int id, int pages) =>
      read(AppStorage.read(_doc(id)), pages);

  /// Keeps [ids] for score [id]; null: those its PDF came with.
  static void save(int id, List<String>? ids) => ids == null
      ? AppStorage.remove(_doc(id))
      : AppStorage.write(_doc(id), {'ids': ids});

  /// The ids of [s]'s pages as they are now; null when its PDF can't be
  /// read.
  static Future<List<String>?> now(Score s) async {
    if (kept(s.id, s.pages) case final ids?) return ids;
    final rel = s.file;
    if (rel == null || !AppStorage.persistent) return null;
    if (rel.startsWith('asset:')) return of(hashBytes(rel.codeUnits), s.pages);
    try {
      return of(await hashFile(AppStorage.file(rel)), s.pages);
    } on FileSystemException {
      return null;
    }
  }

  /// The ids after a page edit: [order] has, for each new page, the one of
  /// [before] it was (null for a new one). A page that's there twice keeps
  /// its id the first time. [fresh]: the ids the new PDF would come with.
  static List<String> moved(
    List<String> before,
    List<int?> order,
    List<String> fresh,
  ) {
    final taken = <String>{};
    return [
      for (final (i, from) in order.indexed)
        if (from != null && from < before.length && taken.add(before[from]))
          before[from]
        else
          _unused(fresh[i], {...before, ...taken}, taken),
    ];
  }

  static String _unused(String id, Set<String> not, Set<String> taken) {
    var out = id;
    while (not.contains(out)) {
      out = '$out+';
    }
    taken.add(out);
    return out;
  }
}
