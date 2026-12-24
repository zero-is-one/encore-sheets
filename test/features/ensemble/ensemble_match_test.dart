import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/ensemble/ensemble_protocol.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/ensemble/shared/shared_scores.dart';
import 'package:encore_sheets/features/share/score_package.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import 'ensemble_helpers.dart';
import 'shared_helpers.dart';

/// Their own part: whose pages turn with the leader's.
void main() {
  late Ensemble leader;
  late Ensemble follower;
  late Score score;

  setUpAll(pdfrxInitialize);

  Ensemble player() => Ensemble.separate(
    timing: quick,
    finder: nowhere,
    store: storeOf('player', -1),
  );

  setUp(() async {
    await openLibrary();
    score = addScore('Prelude');
    leader = Ensemble.separate(timing: quick, finder: nowhere);
    follower = player();
  });

  tearDown(() async {
    await follower.leave();
    await leader.leave();
    await closeLibrary();
  });

  void play(Score s, [int page = 0]) => leader
    ..share(s)
    ..publish((title: s.title, uid: s.uid, page: page));

  Future<void> start({bool keep = false}) async {
    await leader.lead(keep: keep);
    play(score);
    await joinVia(follower, leader, leader.port!);
    await until(() => follower.state != null);
  }

  Future<PageMatch> settled(Score s) async {
    await until(() => follower.matchOf(s) != PageMatch.checking, 'compared');
    return follower.matchOf(s);
  }

  /// [score] as one only the leader's library has.
  Score leadersOnly() =>
      Score(id: 900, title: score.title, uid: 'theirs', file: score.file);

  test('the same PDF follows, whatever its uid', () async {
    final mine = addScore('Prelude', seed: score.id);
    score = leadersOnly();
    await start();
    expect(follower.isLeaderScore(mine), isTrue);
    expect(await settled(mine), PageMatch.follows);
  });

  test('of two scores with one title, the one with its uid', () async {
    final first = addScore('Allegro');
    final second = addScore('Allegro');
    for (final (on, other) in [(first, second), (second, first)]) {
      score = on;
      await start();
      expect(follower.leaderScore?.id, on.id);
      expect(follower.isLeaderScore(on), isTrue);
      expect(follower.isLeaderScore(other), isFalse);
      await follower.leave();
      await leader.leave();
    }
  });

  test("the same title with another PDF doesn't turn", () async {
    final mine = addScore('Prelude', seed: 99);
    score = leadersOnly();
    await start();
    expect(follower.isLeaderScore(mine), isTrue);
    expect(await settled(mine), PageMatch.different);
    expect(follower.received, (0, 0));
    expect(follower.coming, isFalse);
  });

  test(
    'the same uid with another PDF (pages edited) does not either',
    () async {
      final edited = addScore('x', seed: 5);
      final mine = Score(
        id: edited.id,
        title: 'Prelude',
        uid: score.uid,
        file: edited.file,
      );
      await start();
      expect(await settled(mine), PageMatch.different);
    },
  );

  test('a piece in a book matches on its pages too', () async {
    final book = addScore('Book', pages: 40);
    Score piece(int from, int to) => Score(
      id: 100 + from,
      title: 'Waltz',
      file: book.file,
      parent: book.uid,
      from: from,
      to: to,
    );
    score = piece(3, 6);
    await start();
    expect(await settled(piece(3, 6)), PageMatch.follows);
    expect(await settled(piece(4, 7)), PageMatch.different);
    expect(await settled(book), PageMatch.different);
  });

  test('Follow pages anyway is remembered for that pair', () async {
    final mine = addScore('Prelude', seed: 99);
    await start();
    expect(await settled(mine), PageMatch.different);
    follower.followAnyway(mine);
    expect(follower.matchOf(mine), PageMatch.follows);
    await follower.leave();
    follower = player();
    await joinVia(follower, leader, leader.port!);
    await until(() => follower.state != null);
    expect(await settled(mine), PageMatch.follows);
    // Only for that pair.
    final other = addScore('Prelude', seed: 98);
    expect(await settled(other), PageMatch.different);
  });

  test("Read leader's brings their version for the session", () async {
    final mine = addScore('Prelude', seed: 99);
    await start();
    expect(await settled(mine), PageMatch.different);
    follower.readLeaders();
    expect(follower.coming, isTrue);
    await until(() => follower.received == (1, 1));
    final s = follower.leaderScore!;
    expect(SharedScores.has(s), isTrue);
    expect(bytesOf(s), bytesOf(score));
    expect(follower.matchOf(s), PageMatch.follows);
    await follower.leave();
    expect(follower.store.pending?.removed, 1);
    expect(Library.shared.scores, hasLength(2));
  });

  test("a player on the leader's version gets its changed pages", () async {
    addScore('Prelude', seed: 99);
    await start();
    follower.readLeaders();
    await until(() => follower.received == (1, 1));
    final old = follower.leaderScore!;
    final changed = pdfOf(6000, 123);
    AppStorage.file(score.file!).writeAsBytesSync(changed);
    Library.shared.update(score.copyWith(pages: 7));
    Library.bumpRevision(score.id);
    play(Library.shared.byId(score.id));
    await until(() => follower.leaderScore?.id != old.id, 'the new pages');
    expect(bytesOf(follower.leaderScore!), changed);
    expect(follower.leaderScore!.pages, 7);
  });

  test('a copy asked for obeys the same rule', () async {
    for (final keep in [false, true]) {
      await start(keep: keep);
      follower.askForCopy();
      await until(() => leader.peers.single.wants != null);
      expect(await leader.sendCopy(leader.peers.single), isTrue);
      await until(() => follower.received == (1, 1));
      await leader.leave();
      await until(() => follower.store.pending != null);
      final s = follower.store.pending!;
      expect(s.entries, hasLength(keep ? 1 : 0));
      expect(s.removed, keep ? 0 : 1);
      keep ? follower.store.removeAll(s) : follower.store.acknowledge(s);
    }
  });

  test('a copy for the library comes only when asked for', () async {
    // One that opens: others aren't added.
    AppStorage.file(score.file!).writeAsBytesSync(
      File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync(),
    );
    final data = base64Encode(await scorePackage(score));
    final copy = {'uid': 'theirs', 'title': 'Prelude', 'data': data};
    var page = 0;
    // What the leader sent before a page turn has been heard after it.
    Future<int> added({bool asked = false}) async {
      final before = Library.shared.scores.length;
      if (asked) follower.askForCopy();
      leader.peers.single.link.send({'t': EnsembleMsg.copy, ...copy});
      play(score, ++page);
      await until(() => follower.state?.page == page);
      if (asked && follower.leaderVersion < 2) {
        await until(() => Library.shared.scores.length > before, 'the copy');
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return Library.shared.scores.length - before;
    }

    await start();
    expect(await added(), 0);
    // This version shares it for the session instead.
    expect(await added(asked: true), 0);
    await follower.leave();
    await joinVia(follower, leader, leader.port!);
    follower.leaderVersion = 1;
    expect(await added(), 0);
    expect(await added(asked: true), 1);
    expect(await added(), 0);
  });

  test('the remote control turns every page, as before', () async {
    final mine = addScore('Prelude', seed: 99);
    await leader.lead(asRemote: true);
    leader.openScore(LibraryEntry(uid: score.uid, title: score.title));
    await joinVia(follower, leader, leader.port!);
    await until(() => follower.state != null);
    expect(follower.matchOf(mine), PageMatch.follows);
    expect(follower.matchOf(score), PageMatch.follows);
  });

  test("a piece is compared again after its book's pages change", () async {
    final book = addScore('Book', pages: 40);
    score = Library.shared.addItem(book, title: 'Waltz', from: 3, to: 6);
    await start();
    expect(await settled(score), PageMatch.follows);
    AppStorage.file(book.file!).writeAsBytesSync(pdfOf(6000, 77));
    Library.bumpRevision(book.id);
    // The leader hasn't said so yet.
    expect(await settled(score), PageMatch.different);
    play(score);
    await until(() => follower.matchOf(score) == PageMatch.follows);
  });
}
