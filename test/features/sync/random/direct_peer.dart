import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/models/item_uid.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_memory.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/peer_memory.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';

import 'world.dart';

/// The device in use, whose library is still its own after the process was
/// another device for a while.
class SwitchedSide extends LocalSide {
  @override
  bool get isCurrent => true;
}

/// Device [other] as [host] syncs with it directly: what `RemoteDevicePeer`
/// and `DeviceJoiner` do between them, with the process switched to that
/// device for each request.
class DirectPeer extends SyncPeer {
  DirectPeer(this.world, this.host, this.other);

  final World world;
  final int host;
  final int other;
  final _files = <String, String>{};
  String? _mark;
  SyncMemory? _applied;

  @override
  String get id => 'device-$other';

  @override
  String get name => 'Device $other';

  @override
  bool follows(String mark) => mark == _mark;

  @override
  SyncMemory? get applied => _applied;

  Future<T> _there<T>(Future<T> Function() work) async {
    await world.on(other);
    try {
      return await work();
    } finally {
      await world.on(host);
    }
  }

  static Map<String, Object?> _sent(Map<String, Object?> j) =>
      (jsonDecode(jsonEncode(j)) as Map).cast();

  @override
  Future<Snapshot> snapshot(SyncLog log, SyncProgress progress) =>
      _there(() async {
        final side = LocalSide();
        final s = await side.snapshot();
        _mark = PeerMemory.of('device-$host')?.mark;
        for (final hash in s.files.keys) {
          if (side.file(hash) case final f?) _files[hash] = f.path;
        }
        return Snapshot.fromJson(_sent(s.toJson()));
      });

  @override
  Future<void> fetch(FileRef ref, File dest) =>
      File(_files[ref.hash]!).copy(dest.path);

  @override
  Future<void> apply(
    SidePlan plan,
    FileSource local,
    SyncLog log,
    SyncProgress progress,
  ) async {
    final theirs = SidePlan.fromJson(_sent(plan.toJson()));
    final files = {for (final h in theirs.files.keys) h: local(h)};
    await _there(() async {
      final side = LocalSide();
      await side.snapshot();
      await LocalApplier(
        files: (h) => files[h] ?? side.file(h),
        fingerprints: side.fingerprints,
      ).apply(theirs);
      final now = await side.saved(only: theirs.touched);
      _applied = SyncMemory.fromJson(_sent(fingerprintsOf(now).toJson()));
    });
  }

  @override
  Future<String?> remember(SyncMemory memory) async {
    final mark = newUid();
    await _there(
      () => PeerMemory.save(
        'device-$host',
        mark: mark,
        memory: SyncMemory.fromJson(_sent(memory.toJson())),
      ),
    );
    return _mark = mark;
  }
}
