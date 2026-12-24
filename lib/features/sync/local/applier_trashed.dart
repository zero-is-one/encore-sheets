part of 'applier.dart';

/// Scores that come back over the copy in this device's Trash.
extension on LocalApplier {
  /// Gives the scores in the Trash the uids the categories of library
  /// [group] take, where it has one of the same name instead of one here:
  /// they'd come back without their values.
  void _renameInTrash(Library lib, SideGroup group) {
    final had = lib.libraries.where((l) => l.uid == group.uid).firstOrNull;
    if (had == null || lib.trash.isEmpty) return;
    final now = categoriesFromJson(group.data['categories']);
    final kept = {for (final c in now) c.uid};
    final known = {for (final c in had.categories) c.uid};
    final to = <String, String>{};
    for (final c in had.categories) {
      if (kept.contains(c.uid)) continue;
      final same = now.where(
        (x) => !known.contains(x.uid) && sameValue(x.name, c.name),
      );
      if (same.length == 1) to[c.uid] = same.single.uid;
    }
    if (to.isEmpty) return;
    for (final t in lib.trash.toList()) {
      final s = t.score;
      if (!s.categories.keys.any(to.containsKey)) continue;
      lib.putInTrash(
        s.copyWith(
          categories: {
            for (final e in s.categories.entries) to[e.key] ?? e.key: e.value,
          },
        ),
      );
    }
  }
}
