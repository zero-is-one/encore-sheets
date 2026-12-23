import 'dart:io';

import '../local/applier.dart' show FileSource;
import '../local/fingerprints.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../run/sync_peer.dart';
import 'cloud_folder.dart';
import 'sync_drive.dart';

/// The scores' files in a sync folder, kept in step with its [index].
///
/// What the folder's `library.json` says is there must be there, even when
/// a sync stops half-way. So new files go in first without touching the
/// others ([send]); renaming and deleting wait until the library is
/// written ([tidy]). A sync that stops while tidying is picked up by the
/// next one ([settle]).
class CloudFiles {
  CloudFiles(this.drive, this.index);

  final SyncDrive drive;
  final FolderIndex index;

  /// [path] as the drive tells files apart.
  String _key(String path) => drive.ignoresCase ? path.toLowerCase() : path;

  /// Where each of [snap]'s files belongs, by content hash. Scores with the
  /// same file share it, under the first one's name.
  static Map<String, String> wanted(Snapshot snap) {
    final want = <String, String>{};
    void add(FileRef? f, String kind, String name, String uid) {
      if (f == null) return;
      want.putIfAbsent(
        f.hash,
        () => CloudFolder.pathFor(kind, name, uid, f.ext),
      );
    }

    for (final s in snap.scores.values) {
      add(s.pdf, 'scores', s.title, s.uid);
      add(s.audio, 'audio', s.title, s.uid);
    }
    for (final p in snap.papers.values) {
      add(p.pdf, 'papers', p.name, p.uid);
    }
    return want;
  }

  /// Uploads the files of [want] the folder hasn't got. One whose place is
  /// still taken by another file waits beside it until [tidy]. [before] is
  /// what the folder's library wanted until now.
  Future<void> send(
    Map<String, String> want,
    Set<String> before,
    FileSource local,
    SyncLog log,
    SyncProgress progress,
  ) async {
    for (final hash in want.keys) {
      final entry = index.files[hash];
      if (entry == null || before.contains(hash) || local(hash) == null) {
        continue;
      }
      // Left over from a deleted score, and used again: it may be gone, or
      // another file may have its place.
      if (await _isAt(entry.path, hash, entry) == false) {
        index.files.remove(hash);
      }
    }
    final taken = {for (final f in index.files.values) _key(f.path)};
    final upload = [
      for (final e in want.entries)
        if (!index.files.containsKey(e.key)) e,
    ];
    for (final (i, e) in upload.indexed) {
      final file = local(e.key);
      if (file == null) continue;
      log(
        SyncEvent(
          SyncEventKind.sending,
          index: i + 1,
          count: upload.length,
          name: e.value.split('/').last,
        ),
      );
      final path = taken.contains(_key(e.value))
          ? CloudFolder.beside(e.value, e.key)
          : e.value;
      final rev = await drive.upload(path, file);
      taken.add(_key(path));
      index.files[e.key] = IndexEntry(
        path: path,
        size: file.lengthSync(),
        rev: rev,
        modified: DateTime.now(),
      );
      progress(i + 1, upload.length);
    }
  }

  /// Deletes the files nothing in [want] uses and gives the others their
  /// names. True when the [index] changed. What can't be done now is left
  /// for the next sync. Stops when the folder's library isn't [ours] any
  /// more: another device tidies by its own then.
  Future<bool> tidy(
    Map<String, String> want,
    Future<bool> Function() ours,
  ) async {
    var stopped = false;
    Future<bool> goOn() async {
      try {
        return !stopped && !(stopped = !await ours());
      } on Object {
        stopped = true;
        return false;
      }
    }

    var changed = false;
    for (final MapEntry(key: hash, value: f) in <MapEntry<String, IndexEntry>>[
      ...index.files.entries,
    ]) {
      if (want.containsKey(hash) || f.source) continue;
      final shared = index.files.entries.any(
        (e) => e.key != hash && _key(e.value.path) == _key(f.path),
      );
      if (!shared) {
        // Another file may have its place since: that one stays.
        final there = await _isAt(f.path, hash, f);
        // Asked last: right before the folder changes.
        if (!await goOn()) return changed;
        if (there == null || there && !await _delete(f.path)) continue;
      }
      index.files.remove(hash);
      changed = true;
    }
    final moved = await _place(want, (hash, f, to, _) async {
      if (stopped) return null;
      final there = await _isAt(f.path, hash, f);
      if (!await goOn() || there == null) return null;
      if (!there) return _movedTo(hash, f, to);
      try {
        await drive.move(f.path, to);
      } on Object {
        return _movedTo(hash, f, to);
      }
      try {
        // Some services give a moved file a new one.
        return (await drive.stat(to))?.rev ?? f.rev;
      } on Object {
        return f.rev;
      }
    });
    return moved || changed;
  }

  /// Finds files an earlier sync moved without getting to say so in the
  /// folder's library, also over one that [want] has no use for. Those in
  /// neither place are taken out of the [index]: a device that has them
  /// sends them again. True when there were any.
  Future<bool> settle(Map<String, String> want) async {
    final gone = <String>[];
    await _place(
      want,
      (hash, f, to, old) =>
          _movedTo(hash, f, to, old: old, onGone: () => gone.add(hash)),
      over: true,
    );
    gone.forEach(index.files.remove);
    return gone.isNotEmpty;
  }

  /// The files in the [index] that the folder hasn't got.
  Future<List<String>> missing() async {
    final there = {for (final i in await drive.listAll()) _key(i.path)};
    return [
      for (final MapEntry(key: hash, value: f) in index.files.entries)
        if (!there.contains(_key(f.path)) && await drive.stat(f.path) == null)
          hash,
    ];
  }

  /// Tries [place] on each file not at its place in [want], if no other
  /// file is there; it returns the file's rev once it is there. Placing one
  /// can make room for the next. With [over], the files listed at a place
  /// that aren't wanted any more don't keep it, and are given to [place].
  /// True when any was placed.
  Future<bool> _place(
    Map<String, String> want,
    Future<String?> Function(
      String hash,
      IndexEntry f,
      String to,
      List<IndexEntry> old,
    )
    place, {
    bool over = false,
  }) async {
    final taken = {for (final f in index.files.values) _key(f.path)};
    var left = [
      for (final MapEntry(key: hash, value: to) in want.entries)
        if (index.files[hash] case final f? when !f.source && f.path != to)
          (hash: hash, to: to),
    ];
    var any = false;
    for (var again = true; again;) {
      again = false;
      final blocked = <({String hash, String to})>[];
      for (final m in left) {
        final f = index.files[m.hash]!;
        final from = _key(f.path), to = _key(m.to);
        // Only its capitals change: the place is its own.
        final there = {
          if (to != from && taken.contains(to))
            for (final e in index.files.entries)
              if (_key(e.value.path) == to) e.key: e.value,
        };
        if (there.isNotEmpty &&
            (!over ||
                there.entries.any(
                  (e) => e.value.source || want.containsKey(e.key),
                ))) {
          blocked.add(m);
          continue;
        }
        final rev = await place(m.hash, f, m.to, [...there.values]);
        if (rev == null) continue;
        there.keys.forEach(index.files.remove);
        index.files[m.hash] = IndexEntry(
          path: m.to,
          size: f.size,
          rev: rev,
          modified: f.modified,
        );
        taken
          ..remove(from)
          ..add(to);
        any = again = true;
      }
      left = blocked;
    }
    return any;
  }

  /// The rev at [to] of file [hash], listed as [f], when it's there instead
  /// of at its old place, else null. [old] are the files listed at [to].
  /// [onGone] hears when nothing is at its old place either.
  Future<String?> _movedTo(
    String hash,
    IndexEntry f,
    String to, {
    List<IndexEntry> old = const [],
    void Function()? onGone,
  }) async {
    try {
      if (await _isAt(f.path, hash, f) != false) return null;
      final now = await drive.stat(to);
      if (now != null && now.size == f.size) {
        final sure = now.rev.isNotEmpty && now.rev == f.rev;
        if (old.isEmpty || sure || await _hashAt(to) == hash) return now.rev;
      }
      if (onGone != null && await drive.stat(f.path) == null) onGone();
      return null;
    } on Object {
      return null;
    }
  }

  /// Whether the file at [path] is [hash], listed as [f]; null when it
  /// can't be told now.
  Future<bool?> _isAt(String path, String hash, IndexEntry f) async {
    try {
      final now = await drive.stat(path);
      if (now == null || now.size != f.size) return false;
      if (now.rev.isNotEmpty && now.rev == f.rev) return true;
      // The content is in the name.
      if (CloudFolder.isBeside(path)) return true;
      // The service gives no revs, or a new one to a file it moved.
      return await _hashAt(path) == hash;
    } on Object {
      return null;
    }
  }

  Future<String> _hashAt(String path) async {
    final dir = await Directory.systemTemp.createTemp('encore-check-');
    try {
      final file = File('${dir.path}/file');
      await drive.download(path, file);
      return await hashFile(file);
    } finally {
      await dir.delete(recursive: true);
    }
  }

  /// Whether the file at [path] is gone now.
  Future<bool> _delete(String path) async {
    try {
      await drive.delete(path);
      return true;
    } on Object {
      try {
        return await drive.stat(path) == null;
      } on Object {
        return false;
      }
    }
  }
}
