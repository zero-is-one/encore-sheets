import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/ensemble/ensemble_protocol.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ensemble_helpers.dart';

void main() {
  late Ensemble leader;
  late Ensemble follower;

  setUp(() async {
    leader = Ensemble.separate();
    follower = Ensemble.separate();
    await leader.lead();
    final joined = await follower.join(leader.code!);
    expect(joined, EnsembleJoin.joined);
    await until(() => leader.peers.length == 1);
  });

  tearDown(() async {
    await follower.leave();
    await leader.leave();
  });

  test('the follower hears where the leader is and its commands', () async {
    final moved = <EnsembleState>[];
    final commands = <(RemoteCommand, int?)>[];
    follower
      ..onLeaderMoved = moved.add
      ..onCommand = ((c, p) => commands.add((c, p)));
    leader
      ..publish((title: 'Prelude', uid: 'u1', page: 2))
      ..command(RemoteCommand.next)
      ..command(RemoteCommand.page, page: 7);
    await until(() => commands.length == 2);
    expect(moved.single, (title: 'Prelude', uid: 'u1', page: 2));
    expect(commands, [(RemoteCommand.next, null), (RemoteCommand.page, 7)]);
  });

  test('the remote can open the same score again', () async {
    await leader.lead(asRemote: true);
    await follower.join(leader.code!);
    final moved = <EnsembleState>[];
    follower.onLeaderMoved = moved.add;
    const etude = LibraryEntry(uid: 'u1', title: 'Etude');
    leader
      ..openScore(etude)
      ..openScore(etude);
    await until(() => moved.length == 2);
  });

  test('the leader sees how each follower is held and its page', () async {
    follower.report(
      const PeerStatus(name: '', portrait: true, page: 4, pages: 10),
    );
    await until(() => leader.peers.single.status.pages == 10);
    final s = leader.peers.single.status;
    expect((s.portrait, s.page), (true, 4));
  });

  test('the remote lists the scores every follower has', () async {
    expect(leader.sharedLibrary, isNull);
    leader.askLibraries();
    await until(() => leader.sharedLibrary != null);
    final titles = {for (final s in Library.shared.visibleScores) s.title};
    expect(leader.sharedLibrary!.map((e) => e.title).toSet(), titles);
  });

  test('one that joins while the list is open is asked too', () async {
    leader.askLibraries();
    await until(() => leader.sharedLibrary != null);
    final late = Ensemble.separate();
    addTearDown(late.leave);
    await late.join(leader.code!);
    await until(() => leader.peers.length == 2);
    await until(() => leader.sharedLibrary != null, 'the late one answers');
    leader.doneWithLibraries();
  });

  test('a spread follower turns the leader and asks for copies', () async {
    final turns = <(int, String?)>[];
    final wanted = <String>[];
    leader
      ..onFollowerTurn = ((dir, action) => turns.add((dir, action)))
      ..onCopyWanted = ((_, title) => wanted.add(title))
      ..publish((title: 'Nowhere here', uid: 'zz', page: 0));
    await until(() => follower.state != null);
    expect(follower.leaderScore, isNull);
    follower
      ..spread = true
      ..reportSpread()
      ..turnSpread(-1)
      ..turnSpread(1, action: 'jumpOrTurn')
      ..askForCopy();
    await until(() => wanted.isNotEmpty);
    expect(turns, [(-1, null), (1, 'jumpOrTurn')]);
    expect(wanted, ['Nowhere here']);
    expect(leader.peers.single.wants?.title, 'Nowhere here');
  });

  test("a player that isn't the other page doesn't turn it", () async {
    final asked = <Object>[];
    leader
      ..onFollowerTurn = ((dir, _) => asked.add(dir))
      ..onFollowerTap = ((page, _) => asked.add(page))
      ..onCopyWanted = ((_, title) => asked.add(title))
      ..publish((title: 'Nowhere here', uid: 'zz', page: 0));
    await until(() => follower.state != null);
    follower
      ..turnSpread(1)
      ..tapSpread(0, Offset.zero)
      ..askForCopy();
    await until(() => asked.contains('Nowhere here'));
    expect(asked, ['Nowhere here']);
  });
}
