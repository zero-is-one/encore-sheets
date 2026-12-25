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

  /// More files than this are looked at by listing the folder.
  static const _many = 20;

  /// What [send] uploaded, by hash.
  final _sent = <String>{};

  /// The folder's files by place, while [settle] looks at [_many].
  Map<String, DriveItem>? _listed;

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

  /// Uploads the files of [want] the folder hasn't got. Each waits beside
  /// its place until [tidy], under a name no other file has: another device
  /// may have put its own there since the [index] was read. [before] is what
  /// the folder's library wanted until now.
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
      final path = CloudFolder.beside(e.value, e.key);
      final began = file.lastModifiedSync();
      final rev = await drive.upload(path, file);
      if (!await _isStill(file, began, e.key)) {
        // Its pages were edited since this device was read: listed under
        // this hash, it would be damaged to every other device.
        try {
          await drive.deleteAll(path);
        } on Object {
          // In no index: the next one sent there replaces it.
        }
        throw const SyncConflict(edited: true);
      }
      _sent.add(e.key);
      index.files[e.key] = IndexEntry(
        path: path,
        size: file.lengthSync(),
        rev: rev,
        modified: DateTime.now(),
      );
      progress(i + 1, upload.length);
    }
  }

  /// Whether [file], last modified when its upload [began], is still
  /// [hash].
  static Future<bool> _isStill(File file, DateTime began, String hash) async {
    try {
      return file.lastModifiedSync() == began && await hashFile(file) == hash;
    } on FileSystemException {
      return false;
    }
  }

  /// Whether [tidy] changed the [index].
  bool changed = false;

  /// Deletes the files nothing in [want] uses and gives the others their
  /// names. What can't be done now is left for the next sync. Stops when the
  /// folder's library isn't [ours] any more: another device tidies by its
  /// own then. ([progress] may throw to stop it too.)
  Future<void> tidy(
    Map<String, String> want,
    Future<bool> Function() ours,
    SyncProgress progress,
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

    for (final MapEntry(key: hash, value: f) in <MapEntry<String, IndexEntry>>[
      ...index.files.entries,
    ]) {
      if (want.containsKey(hash) || f.source) continue;
      final shared = index.files.entries.any(
        (e) => e.key != hash && _key(e.value.path) == _key(f.path),
      );
      if (!shared) {
        // Another file may have its place since: that one stays.
        final DriveItem? there;
        try {
          there = await _itemAt(f.path, hash, f);
        } on Object {
          continue;
        }
        // Asked last: right before the folder changes.
        if (!await goOn()) return;
        if (there != null && !await _delete(there)) continue;
      }
      index.files.remove(hash);
      changed = true;
    }
    final total = _misplaced(want).length;
    final moved = <String>[];
    await _place(want, (hash, f, to, _) async {
      if (stopped) return null;
      progress(moved.length, total);
      final there = _sent.contains(hash) ? true : await _isAt(f.path, hash, f);
      if (!await goOn() || there == null) return null;
      if (!there) return _movedTo(hash, f, to);
      try {
        await drive.move(f.path, to);
      } on Object {
        return _movedTo(hash, f, to);
      }
      moved.add(hash);
      return f.rev;
    });
    await _newRevs(moved);
  }

  /// Notes the revs of the files that [moved]: some services give them new
  /// ones.
  Future<void> _newRevs(List<String> moved) async {
    try {
      final all = moved.length > _many ? await _list() : null;
      for (final hash in moved) {
        final f = index.files[hash]!;
        final now = all == null ? await drive.stat(f.path) : all[_key(f.path)];
        if (now == null || now.size != f.size) continue;
        index.files[hash] = IndexEntry(
          path: f.path,
          size: f.size,
          rev: now.rev,
          modified: f.modified,
        );
      }
    } on Object {
      // Told by their content then.
    }
  }

  Future<Map<String, DriveItem>> _list() async => {
    for (final i in await drive.listAll()) _key(i.path): i,
  };

  Future<DriveItem?> _stat(String path) async => switch (_listed) {
    null => await drive.stat(path),
    final all => all[_key(path)],
  };

  /// Finds files an earlier sync moved without getting to say so in the
  /// folder's library, also over one that [want] has no use for. Those in
  /// neither place are taken out of the [index]: a device that has them
  /// sends them again. True when there were any.
  Future<bool> settle(Map<String, String> want) async {
    final gone = <String>[];
    if (_misplaced(want).length > _many) {
      try {
        _listed = await _list();
      } on Object {
        return false;
      }
    }
    await _place(
      want,
      (hash, f, to, old) =>
          _movedTo(hash, f, to, old: old, onGone: () => gone.add(hash)),
      over: true,
    );
    _listed = null;
    gone.forEach(index.files.remove);
    return gone.isNotEmpty;
  }

  /// The files in the [index] that the folder hasn't got.
  Future<List<String>> missing() async {
    final there = await _list();
    return [
      for (final MapEntry(key: hash, value: f) in index.files.entries)
        if (!there.containsKey(_key(f.path)) &&
            await drive.stat(f.path) == null)
          hash,
    ];
  }

  /// The files that aren't at their place in [want].
  List<({String hash, String to})> _misplaced(Map<String, String> want) => [
    for (final MapEntry(key: hash, value: to) in want.entries)
      if (index.files[hash] case final f? when !f.source && f.path != to)
        (hash: hash, to: to),
  ];

  /// Tries [place] on each file not at its place in [want], if no other
  /// file is there; it returns the file's rev once it is there. Placing one
  /// can make room for the next. With [over], the files listed at a place
  /// that aren't wanted any more don't keep it, and are given to [place].
  Future<void> _place(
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
    var left = _misplaced(want);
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
        changed = again = true;
      }
      left = blocked;
    }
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
      final now = await _stat(to);
      if (now != null && now.size == f.size) {
        final sure = now.rev.isNotEmpty && now.rev == f.rev;
        if (old.isEmpty || sure || await _hashAt(to) == hash) return now.rev;
      }
      if (onGone != null &&
          await drive.stat(f.path) == null &&
          (_listed == null || await drive.stat(to) == null)) {
        onGone();
      }
      return null;
    } on Object {
      return null;
    }
  }

  /// Whether the file at [path] is [hash], listed as [f]; null when it
  /// can't be told now.
  Future<bool?> _isAt(String path, String hash, IndexEntry f) async {
    try {
      return await _itemAt(path, hash, f) != null;
    } on Object {
      return null;
    }
  }

  /// The file at [path] if it's [hash], listed as [f].
  Future<DriveItem?> _itemAt(String path, String hash, IndexEntry f) async {
    final now = await _stat(path);
    if (now == null || now.size != f.size) return null;
    if (now.rev.isNotEmpty && now.rev == f.rev) return now;
    // The content is in the name.
    if (CloudFolder.isBeside(path)) return now;
    // The service gives no revs, or a new one to a file it moved.
    if (await _hashAt(path) != hash) return null;
    if (now.id.isEmpty) return now;
    // The one just read, if several have that path.
    final still = await drive.stat(path);
    return still?.id == now.id && still?.rev == now.rev ? now : null;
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

  /// Whether [item] is gone from its place now.
  Future<bool> _delete(DriveItem item) async {
    try {
      await drive.deleteItem(item);
      return true;
    } on Object {
      try {
        return await drive.stat(item.path) == null;
      } on Object {
        return false;
      }
    }
  }
}
