import 'dart:io';

import '../local/applier.dart';
import '../model/snapshot.dart';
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

  @override
  Future<Snapshot> snapshot(SyncLog log, SyncProgress progress) async {
    final r = await conn.request({'t': 'snapshot'});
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
    conn.onFile = (hash) async => local(hash);
    await conn.request({'t': 'apply', 'plan': plan.toJson()});
    progress(1, 1);
  }
}
