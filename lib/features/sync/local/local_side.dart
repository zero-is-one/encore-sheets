import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../model/snapshot.dart';
import 'fingerprints.dart';
import 'library_snapshot.dart';
import 'score_sections.dart';
import 'stamp_sync.dart';

/// This device's side of a sync: its library as a [Snapshot], and its
/// files by content (to send them, or to reuse one it already has).
///
/// Reading a large library (every score's marks and ink, fingerprinting
/// new files) takes a while, so it happens in a background isolate: the
/// screen stays responsive and shows progress. Without storage (tests) it
/// reads the library in memory, here.
class LocalSide {
  LocalSide({Fingerprints? fingerprints})
    : fingerprints = fingerprints ?? Fingerprints.load();

  Fingerprints fingerprints;

  /// Library files by hash ("scores/3.pdf"), filled by [snapshot].
  final Map<String, String> _paths = {};

  /// Reads the library ([onScore] hears progress).
  Future<Snapshot> snapshot({
    void Function(int done, int total)? onScore,
  }) async {
    await AppStorage.flush();
    _paths.clear();
    final root = AppStorage.root;
    if (root == null) return _readHere(onScore);
    final r = await _readInBackground(root.parent.path, onScore);
    _paths.addAll(r.paths);
    fingerprints = Fingerprints.fromJson(r.fingerprints);
    await fingerprints.save();
    return r.snapshot;
  }

  Future<Snapshot> _readHere(void Function(int, int)? onScore) async {
    final reader = SectionReader(const StorageDocs(), (rel) async {
      final ref = await fingerprints.of(rel);
      if (ref != null) _paths.putIfAbsent(ref.hash, () => rel);
      return ref;
    }, StampMapper());
    final snap = await snapshotOf(Library.shared, reader, onScore: onScore);
    await fingerprints.save();
    return snap;
  }

  /// This device's file with [hash], if it has one.
  File? file(String hash) {
    final rel = _paths[hash];
    if (rel == null) return null;
    final f = AppStorage.file(rel);
    return f.existsSync() ? f : null;
  }
}

/// What the background read hands back.
typedef _Read = ({
  Snapshot snapshot,
  Map<String, String> paths,
  Map<String, Object?> fingerprints,
});

Future<_Read> _readInBackground(
  String base,
  void Function(int done, int total)? onScore,
) async {
  final port = ReceivePort();
  final done = Completer<_Read>();
  port.listen((m) {
    switch (m) {
      case ('progress', final int d, final int t):
        onScore?.call(d, t);
      case ('done', final _Read r):
        done.complete(r);
        port.close();
      case ('error', final String e):
        done.completeError(StateError(e));
        port.close();
      // An uncaught error in the isolate: [error, stack].
      case [final Object? e, ...]:
        if (!done.isCompleted) done.completeError(StateError('$e'));
        port.close();
    }
  });
  await Isolate.spawn(_readLibrary, (
    port.sendPort,
    base,
  ), onError: port.sendPort);
  return done.future;
}

/// Runs in the background isolate: opens the library folder read-only and
/// builds its snapshot.
Future<void> _readLibrary((SendPort, String) args) async {
  final (out, base) = args;
  try {
    AppStorage.readOnly = true;
    await AppStorage.init(dir: Directory(base));
    final lib = await Library.readFrom(AppStorage.file(LibraryDb.fileName));
    final prints = Fingerprints.load();
    final paths = <String, String>{};
    final reader = SectionReader(const StorageDocs(), (rel) async {
      final ref = await prints.of(rel);
      if (ref != null) paths.putIfAbsent(ref.hash, () => rel);
      return ref;
    }, StampMapper());
    var last = DateTime(0);
    final snap = await snapshotOf(
      lib,
      reader,
      onScore: (d, t) {
        final now = DateTime.now();
        if (d == t || now.difference(last).inMilliseconds > 100) {
          last = now;
          out.send(('progress', d, t));
        }
      },
    );
    out.send((
      'done',
      (snapshot: snap, paths: paths, fingerprints: prints.toJson()),
    ));
  } on Object catch (e) {
    out.send(('error', '$e'));
  } finally {
    AppStorage.closeDatabase();
  }
}
