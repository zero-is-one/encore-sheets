import 'dart:io';
import 'dart:math';

import '../../../core/models/item_uid.dart';
import '../local/applier.dart';
import '../model/snapshot.dart';
import '../model/sync_memory.dart';
import '../model/sync_plan.dart';
import '../run/sync_peer.dart';
import 'connection.dart';

/// The joining device, as the host's sync sees it: its library and files
/// asked for over [conn], and its changes sent for it to make.
class RemoteDevicePeer extends SyncPeer {
  RemoteDevicePeer(
    this.conn, {
    required this.name,
    required this.device,
    this.clockOffset,
  });

  final DeviceConnection conn;

  @override
  final String name;

  /// The joining device's permanent id.
  final String device;

  @override
  final Duration? clockOffset;

  @override
  String get id => 'device-$device';

  /// The mark the joining device has of its last sync with this one.
  String? _mark;

  SyncMemory? _applied;

  @override
  bool follows(String mark) => mark == _mark;

  @override
  SyncMemory? get applied => _applied;

  @override
  Future<String?> remember(SyncMemory memory) async {
    final mark = newUid();
    await conn.request({
      't': 'remember',
      'mark': mark,
      'memory': memory.toJson(),
    });
    return _mark = mark;
  }

  @override
  Future<Snapshot> snapshot(SyncLog log, SyncProgress progress) async {
    final r = await conn.request({'t': 'snapshot'});
    _mark = r['mark'] as String?;
    progress(1, 1);
    return Snapshot.fromJson(((r['s'] as Map?) ?? const {}).cast());
  }

  @override
  Future<void> fetch(FileRef ref, File dest) => conn.fetchFile(ref.hash, dest);

  @override
  Future<void> apply(
    SidePlan plan,
    FileSource local,
    SyncLog log,
    SyncProgress progress,
  ) async {
    var asked = 0;
    SyncCancelled? stopped;
    // The other device asks for the files one by one: it stops between two.
    conn.onFile = (hash) async {
      try {
        progress(min(asked++, plan.files.length), plan.files.length + 1);
      } on SyncCancelled catch (e) {
        stopped = e;
        rethrow;
      }
      return local(hash);
    };
    await sending?.call(null);
    final Map<String, Object?> r;
    try {
      r = await conn.request({'t': 'apply', 'plan': plan.toJson()});
    } on DeviceError catch (e) {
      if (stopped case final s?) throw s;
      // How the joining device refuses changes that don't fit any more.
      if (e.detail != '${const SyncConflict()}') rethrow;
      throw const SyncConflict(edited: true);
    }
    // Nothing said: nothing is known to have landed.
    _applied = SyncMemory.fromJson(((r['has'] as Map?) ?? const {}).cast());
    progress(1, 1);
  }
}
