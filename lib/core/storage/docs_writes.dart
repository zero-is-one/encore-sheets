import 'dart:async';

import 'db/docs_db.dart';

/// Runs statements in one transaction somewhere off the UI isolate (the
/// library's background database connection).
typedef DocsRunner = Future<void> Function(List<DocStatement> statements);

/// The newest version of a document saved a part at a time
/// (`AppStorage.writeParts`): the whole of it, each part, and which parts
/// changed since the last save (null: maybe any, so all of it is
/// compared).
class PendingParts {
  PendingParts(this.whole, this.part, this.keys);

  final Map<String, Object?> Function() whole;
  final Object? Function(String key) part;
  final Set<String>? keys;

  /// This, also saving what [older] (an earlier unsaved version) changed.
  PendingParts after(Object? older) => switch (older) {
    null => this,
    PendingParts(keys: final k?) when keys != null => PendingParts(
      whole,
      part,
      {...k, ...keys!},
    ),
    _ => PendingParts(whole, part, null),
  };

  /// Each changed part's value now (null: gone).
  Map<String, Object?> parts() => {for (final k in keys!) k: part(k)};
}

/// Collects the saves planned in one turn of the event loop and runs them
/// as one transaction ([DocsRunner]), one transaction at a time.
class DocsBatcher {
  DocsBatcher(this.run);

  final DocsRunner run;

  List<DocStatement>? _open;
  Completer<void>? _done;
  Future<void> _last = Future.value();

  /// Runs [statements] with the others submitted alongside; completes
  /// once they're committed.
  Future<void> submit(List<DocStatement> statements) {
    if (statements.isEmpty) return Future.value();
    final open = _open;
    if (open != null) {
      open.addAll(statements);
      return _done!.future;
    }
    final batch = _open = [...statements];
    final done = _done = Completer<void>();
    // After the saves started with this one have planned theirs.
    scheduleMicrotask(() {
      _open = null;
      _done = null;
      _last = _last.then((_) async {
        try {
          await run(batch);
          done.complete();
        } on Object catch (e, s) {
          done.completeError(e, s);
        }
      });
    });
    return done.future;
  }

  /// Waits for every batch submitted so far.
  Future<void> idle() async {
    while (_open != null) {
      await _done!.future.catchError((_) {});
    }
    await _last;
  }
}
