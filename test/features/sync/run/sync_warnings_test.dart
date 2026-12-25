import 'dart:io';

import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:encore_sheets/features/sync/run/sync_warnings.dart';
import 'package:flutter_test/flutter_test.dart';

import '../engine/sides.dart' show score, snap, t;

class _Peer extends SyncPeer {
  _Peer({this.hasTrash = true, this.clockOffset, this.isNew = false});

  @override
  final bool isNew;

  @override
  final bool hasTrash;

  @override
  final Duration? clockOffset;

  @override
  String get id => 'p';

  @override
  String get name => 'Other';

  @override
  Future<Snapshot> snapshot(SyncLog log, SyncProgress progress) async =>
      Snapshot();

  @override
  Future<void> fetch(FileRef ref, File dest) async {}

  @override
  Future<void> apply(
    SidePlan plan,
    FileSource local,
    SyncLog log,
    SyncProgress progress,
  ) async {}
}

void main() {
  test('deletions: more than 10, or more than a quarter', () {
    expect(isMassDelete(1, 3), isFalse);
    expect(isMassDelete(2, 2), isFalse);
    expect(isMassDelete(3, 12), isFalse);
    expect(isMassDelete(3, 11), isTrue);
    expect(isMassDelete(10, 1000), isFalse);
    expect(isMassDelete(11, 1000), isTrue);
  });

  List<SyncWarning> warnings(
    SyncPlan plan, {
    SyncPeer? peer,
    SyncOptions options = const SyncOptions(),
    int scores = 8,
  }) {
    final lib = snap([for (var i = 0; i < scores; i++) score('s$i')]);
    return warningsFor(
      plan,
      peer: peer ?? _Peer(),
      options: options,
      here: lib,
      there: lib,
    );
  }

  test('a deletion warning says where, how many and if there\'s a Trash', () {
    final plan = SyncPlan();
    for (var i = 0; i < 4; i++) {
      plan.there.ops.add(TrashScore(uid: 's$i', title: 'S', at: t(1)));
    }
    final w = warnings(plan, peer: _Peer(hasTrash: false)).single;
    expect(w.kind, SyncWarningKind.massDelete);
    expect((w.side, w.count, w.trash), (SyncSide.there, 4, false));
    expect(warnings(plan).single.trash, isTrue);
  });

  test('replaced markings are asked about once per side', () {
    final plan = SyncPlan();
    plan.replacedInk[SyncSide.there]!.addAll(['s1', 's2']);
    final w = warnings(plan).single;
    expect(w.kind, SyncWarningKind.replacedInk);
    expect((w.side, w.count), (SyncSide.there, 2));
  });

  test('an empty folder is offered this library only when it may get it', () {
    List<SyncWarningKind> asked(SyncDirection direction) => [
      for (final w in warnings(
        SyncPlan(),
        peer: _Peer(isNew: true),
        options: SyncOptions(direction: direction),
      ))
        w.kind,
    ];
    expect(asked(SyncDirection.twoWay), [SyncWarningKind.newFolder]);
    expect(asked(SyncDirection.toOther), [SyncWarningKind.newFolder]);
    expect(asked(SyncDirection.toThis), isEmpty);
  });

  test('the clocks only matter when they decide something', () {
    final peer = _Peer(clockOffset: const Duration(hours: 3));
    final plan = SyncPlan();
    expect(warnings(plan, peer: peer), isEmpty);
    plan.byClock.add((lane: Lane.details, uid: 's1'));
    expect(warnings(plan, peer: peer).single.kind, SyncWarningKind.clockSkew);
  });
}
