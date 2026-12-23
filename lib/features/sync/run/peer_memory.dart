import 'dart:math';

import '../../../core/models/item_uid.dart';
import '../../../core/storage/app_storage.dart';
import '../model/sync_memory.dart';

/// What this device remembers of its last sync with a peer: the
/// fingerprints both sides had ([SyncMemory]), and the [mark] that tells
/// whether the other side still comes from that sync (`SyncPeer.follows`).
/// [sent] is what holds instead once the other side comes from a later sync
/// that didn't finish here ([PeerMemory.sending]).
typedef Remembered = ({
  String mark,
  SyncMemory memory,
  ({String mark, SyncMemory memory})? sent,
});

/// Keeps a [Remembered] per peer, in `sync_memory.json`: never backed up,
/// restored or synced.
///
/// It's only right for a library that comes from that sync, so each record
/// carries a stamp that's also kept in the library's database
/// (`sync_lineage`), a new one every time. A library restored from before
/// the sync, or started over, has another stamp or none: what's remembered
/// is then ignored, and the sync goes on as if it were the first.
abstract final class PeerMemory {
  static const _doc = 'sync_memory';
  static const _lineage = 'sync_lineage';

  /// How many peers are remembered, the latest synced.
  static const _keep = 12;

  static Map<String, Object?> _peers(String doc) =>
      ((AppStorage.read(doc)?['peers'] as Map?) ?? const {})
          .cast<String, Object?>();

  /// What's remembered of [peerId], if it's about the library as it is.
  static Remembered? of(String peerId) {
    try {
      final r = (_peers(_doc)[peerId] as Map?)?.cast<String, Object?>();
      final stamp = (_peers(_lineage)[peerId] as Map?)?['stamp'];
      if (r == null || stamp is! String || r['stamp'] != stamp) return null;
      final sent = (r['sent'] as Map?)?.cast<String, Object?>();
      return (
        mark: r['mark']! as String,
        memory: SyncMemory.fromJson((r['memory']! as Map).cast()),
        sent: sent == null
            ? null
            : (
                mark: sent['mark']! as String,
                memory: SyncMemory.fromJson((sent['memory']! as Map).cast()),
              ),
      );
    } on Object {
      // Unreadable: nothing is remembered.
      return null;
    }
  }

  /// Changes are about to go to [peerId]: until the sync is over ([save]),
  /// [memory] holds once the other side has [mark], and what was remembered
  /// [before] while it hasn't. With no [mark] to tell, [memory] holds.
  static Future<void> sending(
    String peerId, {
    required String? mark,
    required SyncMemory before,
    required SyncMemory memory,
  }) async {
    final all = _peers(_doc);
    final record = (all[peerId] as Map?)?.cast<String, Object?>();
    if (record == null) return;
    AppStorage.write(_doc, {
      'peers': {
        ...all,
        peerId: {
          ...record,
          'memory': (mark == null ? memory : before).toJson(),
          'sent': mark == null
              ? null
              : {'mark': mark, 'memory': memory.toJson()},
        },
      },
    });
    await AppStorage.flush();
  }

  /// Remembers [memory] of [peerId], and waits until it's saved.
  static Future<void> save(
    String peerId, {
    required String mark,
    required SyncMemory memory,
  }) async {
    final stamp = newUid();
    // Counted, as the database doesn't keep the peers in the order they
    // were synced. (Older records have no number: they go first.)
    int turn(Object? record) => ((record as Map?)?['n'] as int?) ?? 0;
    final n =
        [
          for (final doc in [_doc, _lineage]) ..._peers(doc).values.map(turn),
        ].fold(0, max) +
        1;
    Map<String, Object?> put(String doc, Map<String, Object?> record) {
      final all = {..._peers(doc)}..remove(peerId);
      final oldest = [...all.keys]
        ..sort((a, b) => turn(all[a]).compareTo(turn(all[b])));
      oldest.take(max(0, all.length - _keep + 1)).forEach(all.remove);
      return {
        'peers': {
          ...all,
          peerId: {...record, 'n': n},
        },
      };
    }

    AppStorage.write(
      _doc,
      put(_doc, {'stamp': stamp, 'mark': mark, 'memory': memory.toJson()}),
    );
    AppStorage.write(_lineage, put(_lineage, {'stamp': stamp}));
    await AppStorage.flush();
  }
}
