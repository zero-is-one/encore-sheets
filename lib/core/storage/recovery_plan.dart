import 'dart:math' as math;

import 'library_arrival.dart';

/// What a library's database says about a score. [added] (when it was
/// added) stays the same when sync gives the score another uid.
typedef KnownScore = ({
  int id,
  String uid,
  String title,
  String composer,
  int pages,
  String? added,
  String? file,
});

/// Which PDF belongs to which score when the library here (damaged) makes
/// way for a copy: ids are each library's own, so the copy may use the same
/// ones for other scores.
class RecoveryPlan {
  /// [here]: this device's PDFs, and what the library here says of each
  /// (null: it can't be read). [copy]: the scores of the copy, the Trash's
  /// included. [incoming]: the PDFs that come with it, but for those that
  /// are here just so. [used]: the highest id used so far. [other]: the copy
  /// is known to be of another library, so a PDF nothing can be read of is
  /// none of its scores'.
  factory RecoveryPlan({
    required Map<String, KnownScore?> here,
    required Iterable<KnownScore> copy,
    required Set<String> incoming,
    required Set<String> same,
    required String Function(int id) nameFor,
    int used = 0,
    bool other = false,
  }) {
    final byId = {for (final s in copy) s.id: s};
    final claimed = {for (final s in copy) ?s.file};
    final ids = {...byId.keys};
    final inCopy = finder(copy);

    // The ids don't mean the same scores in both.
    final apart =
        other ||
        here.entries.any(
          (e) => switch (e.value) {
            null => false,
            final s => switch (inCopy(s)) {
              null => claimed.contains(e.key),
              final c => isOwn(c.file) && c.file != e.key,
            },
          },
        );
    var last = [
      used,
      ...byId.keys,
      for (final p in here.keys.followedBy(incoming)) idOf(p) ?? 0,
      for (final s in here.values) s?.id ?? 0,
    ].fold(0, math.max);

    final out = <String>[];
    final moved = <String, String>{};
    final pdfs = <DevicePdf>[];
    void keep(String path, int id, KnownScore? s) => pdfs.add((
      id: id,
      path: path,
      uid: s?.uid ?? '',
      title: s?.title ?? nameFor(id),
      composer: s?.composer ?? '',
      pages: s?.pages,
    ));

    for (final MapEntry(key: path, value: s) in here.entries) {
      // The very same file, whichever score has it.
      if (same.contains(path)) continue;
      final there = s == null ? null : inCopy(s);
      final target = there != null && isOwn(there.file)
          ? there.file
          : s == null && !apart && claimed.contains(path)
          ? path
          : null;
      if (target == null) {
        // A score of its own, under its old id if that's free.
        final id = s?.id ?? idOf(path)!;
        if (claimed.contains(path) || incoming.contains(path) || !ids.add(id)) {
          final to = 'scores/${++last}.pdf';
          out.add(path);
          moved[path] = to;
          keep(to, last, s);
        } else {
          keep(path, id, s);
        }
      } else if (incoming.contains(target) || same.contains(target)) {
        // The copy's own version of it comes back.
        out.add(path);
      } else if (target != path) {
        out.add(path);
        moved[path] = target;
      }
    }
    // PDFs in the copy no score of it has.
    for (final path in incoming) {
      final id = idOf(path);
      if (id == null || claimed.contains(path)) continue;
      if (ids.add(id)) keep(path, id, null);
    }
    return RecoveryPlan._(out: out, moved: moved, pdfs: pdfs);
  }

  const RecoveryPlan._({
    required this.out,
    required this.moved,
    required this.pdfs,
  });

  /// This device's PDFs that make room.
  final List<String> out;

  /// Those of them that come back, under another name.
  final Map<String, String> moved;

  /// The PDFs that become scores of their own.
  final List<DevicePdf> pdfs;

  /// Finds a score of another library in [copy]: by its uid, else by its id
  /// and when it was added. Null when it isn't there.
  static KnownScore? Function(KnownScore s) finder(Iterable<KnownScore> copy) {
    final byUid = {for (final s in copy) s.uid: s};
    final byId = {for (final s in copy) s.id: s};
    return (s) {
      final twin = byId[s.id];
      return byUid[s.uid] ??
          (twin != null && twin.added != null && twin.added == s.added
              ? twin
              : null);
    };
  }

  /// Whether [here] and [copy] are the same library at two times.
  static bool sameLibrary(
    Iterable<KnownScore> here,
    Iterable<KnownScore> copy,
  ) {
    final byId = {for (final s in copy) s.id: s};
    final common = [
      for (final s in here)
        if (byId[s.id] case final c?)
          c.uid == s.uid || (c.added != null && c.added == s.added),
    ];
    return common.isNotEmpty && common.every((same) => same);
  }

  /// Whether [file] is a score's PDF in the library folder.
  static bool isOwn(String? file) => file != null && idOf(file) != null;

  /// The id in the name of a PDF in the library folder ("scores/3.pdf",
  /// or "scores/3-x1y2.pdf" as a restore may name one).
  static int? idOf(String path) =>
      int.tryParse(_name.firstMatch(path)?.group(1) ?? '');

  static final _name = RegExp(r'^scores/(\d+)(?:-\w+)?\.pdf$');
}
