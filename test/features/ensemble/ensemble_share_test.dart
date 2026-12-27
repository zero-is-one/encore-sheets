import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/ensemble/net/file_fetch.dart';
import 'package:encore_sheets/features/ensemble/shared/outgoing.dart';
import 'package:encore_sheets/features/ensemble/shared/pdf_key.dart';
import 'package:encore_sheets/features/ensemble/shared/shared_scores.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Color;

import 'ensemble_helpers.dart';
import 'shared_helpers.dart';

void main() {
  late Ensemble leader;
  late Ensemble follower;
  late FlakyWifi wifi;
  late List<Score> set;

  setUp(() async {
    await openLibrary();
    set = [
      for (final t in ['One', 'Two', 'Three']) addScore(t),
    ];
    leader = Ensemble.separate(timing: quick, finder: nowhere);
    follower = Ensemble.separate(
      timing: quick,
      finder: nowhere,
      store: storeOf('player', -1),
    );
  });

  tearDown(() async {
    await follower.leave();
    await leader.leave();
    await wifi.close();
    await closeLibrary();
  });

  Future<void> lead({
    EnsembleReads reads = EnsembleReads.leaders,
    bool markings = true,
    bool keep = false,
  }) async {
    await leader.lead(reads: reads, markings: markings, keep: keep);
    wifi = await FlakyWifi.between(leader.port!);
  }

  /// The leader's reader shows page [page] of [s], read from [set].
  void play(Score s, [int page = 0]) {
    leader
      ..share(s, set)
      ..publish((title: s.title, uid: s.uid, page: page));
  }

  Future<void> all(Ensemble e, int n) =>
      until(() => e.received == (n, n), 'all $n scores (has ${e.received})');

  test('a setlist is sent ahead, with the score being played first', () async {
    await lead();
    play(set[1]);
    final came = <String>[];
    follower.store.addListener(() {
      final s = follower.store.session(leader.sessionId!);
      for (final e in s?.entries ?? const <SharedEntry>[]) {
        if (!came.contains(e.score.title)) came.add(e.score.title);
      }
    });
    await joinVia(follower, leader, wifi.port);
    expect(follower.reads, EnsembleReads.leaders);
    await all(follower, 3);
    expect(came, ['Two', 'Three', 'One']);
    final s = follower.leaderScore!;
    expect(s.title, 'Two');
    expect(SharedScores.has(s), isTrue);
    expect(bytesOf(s), bytesOf(set[1]));
    expect(follower.matchOf(s), PageMatch.follows);
    expect(follower.isLeaderScore(set[1]), isFalse);
    // Not in the library.
    expect(Library.shared.scores, hasLength(3));
    await until(() => leader.peers.single.hasAll, 'the leader knows');
  });

  test(
    'a changed PDF arrives even with identical details and markings',
    () async {
      await lead();
      final s = set.first;
      play(s);
      await joinVia(follower, leader, wifi.port);
      await all(follower, 3);
      final old = follower.sharedScore(s.uid)!;
      follower.store.reading(old.id, shown: true);
      final replacement = pdfOf(6000, 123);
      File(Library.pathOf(s)!).writeAsBytesSync(replacement);
      Library.bumpRevision(s.id);
      play(s);
      await until(() => follower.sharedScore(s.uid)?.id != old.id, 'new PDF');
      expect(bytesOf(follower.sharedScore(s.uid)!), replacement);
      expect(bytesOf(old), isNot(replacement));
      follower.store.reading(old.id, shown: false);
      expect(bytesOf(follower.sharedScore(s.uid)!), replacement);
    },
  );

  test('updated markings keep the shared PDF until the session ends', () async {
    await lead();
    final s = set.first;
    play(s);
    await joinVia(follower, leader, wifi.port);
    await all(follower, 3);
    final old = follower.sharedScore(s.uid)!;
    final file = SharedScores.pdfFile((await PdfKey.of(s))!);
    draw(s);
    Library.bumpRevision(s.id);
    play(s);
    await until(() => follower.sharedScore(s.uid)?.id != old.id, 'new ink');
    final updated = follower.sharedScore(s.uid)!;
    expect(ScoreInk.of(updated.id).on(1), hasLength(1));
    expect(bytesOf(updated), bytesOf(s));
    await follower.leave();
    expect(file.existsSync(), isFalse);
  });

  test('someone who joins late gets everything too', () async {
    await lead();
    play(set[0]);
    await joinVia(follower, leader, wifi.port);
    await all(follower, 3);
    final late = Ensemble.separate(
      timing: quick,
      finder: nowhere,
      store: storeOf('late', -1000),
    );
    addTearDown(late.leave);
    play(set[2], 3);
    await joinVia(late, leader, wifi.port);
    await all(late, 3);
    expect(late.leaderScore?.title, 'Three');
    expect(late.state?.page, 3);
    await late.leave();
  });

  test('a score added to the setlist follows', () async {
    await lead();
    play(set[0]);
    await joinVia(follower, leader, wifi.port);
    await all(follower, 3);
    set.add(addScore('Encore'));
    play(set[0], 1);
    await all(follower, 4);
    play(set[3]);
    await until(() => follower.leaderScore?.title == 'Encore');
  });

  test('a lost connection leaves the scores readable', () async {
    await lead();
    play(set[0]);
    await joinVia(follower, leader, wifi.port);
    await all(follower, 3);
    wifi.frozen = true;
    await until(() => follower.connection == EnsembleConnection.lost);
    expect(bytesOf(follower.leaderScore!), bytesOf(set[0]));
    expect(follower.store.pending, isNull);
    // Back: nothing is fetched a second time.
    final ids = [for (final s in set) follower.sharedScore(s.uid)!.id];
    wifi.frozen = false;
    play(set[0], 2);
    await until(() => !follower.away && follower.state?.page == 2);
    await all(follower, 3);
    expect([for (final s in set) follower.sharedScore(s.uid)!.id], ids);
  });

  test('a file that breaks off goes on from where it stopped', () async {
    set = [addScore('Symphony', size: 600000)];
    await lead();
    play(set[0]);
    wifi.breakAfter = 250000;
    await joinVia(follower, leader, wifi.port);
    await all(follower, 1);
    expect(bytesOf(follower.leaderScore!), bytesOf(set[0]));
    // From the start each time it would never have got through, let alone
    // in about one file's worth.
    expect(wifi.carried, lessThan(1000000));
  });

  test('pages turn at once while a big file is coming', () async {
    set = [addScore('Opera', size: 12 * 1024 * 1024)];
    await lead();
    play(set[0]);
    wifi.bytesPerSecond = 6 * 1024 * 1024;
    await joinVia(follower, leader, wifi.port);
    await until(() => wifi.carried > 500000, 'the file under way');
    var slowest = Duration.zero;
    for (var page = 1; page <= 10; page++) {
      final t = Stopwatch()..start();
      play(set[0], page);
      await until(() => follower.state?.page == page);
      if (t.elapsed > slowest) slowest = t.elapsed;
    }
    expect(follower.coming, isTrue, reason: 'still under way');
    expect(slowest, lessThan(const Duration(milliseconds: 300)));
    wifi.bytesPerSecond = null;
    await all(follower, 1);
  });

  test(
    'only players in the session can fetch, and only shared files',
    () async {
      final other = addScore('Private');
      await lead();
      play(set[0]);
      await joinVia(follower, leader, wifi.port);
      await all(follower, 3);
      Future<FetchFailure?> fetch(String token, String hash, int size) async {
        final part = SharedScores.partFile('test');
        try {
          await FileFetch(
            spot: (address: '127.0.0.1', port: leader.port!),
            token: token,
            hash: hash,
            size: size,
            part: part,
            connect: quick.connect,
            quiet: quick.lost,
          ).run();
          return null;
        } on FetchException catch (e) {
          return e.why;
        } finally {
          if (part.existsSync()) part.deleteSync();
        }
      }

      final token = leader.peers.single.token;
      final shared = leader.peers.single.files.values.first;
      final secret = (await PdfKey.of(other))!;
      expect(await fetch(token, shared.hash, shared.size), isNull);
      expect(await fetch('', shared.hash, shared.size), FetchFailure.refused);
      expect(
        await fetch('nope', shared.hash, shared.size),
        FetchFailure.refused,
      );
      expect(await fetch(token, secret, 5000), FetchFailure.refused);
    },
  );

  group('markings', () {
    test("the leader's ink, links and buttons come along", () async {
      draw(set[0]);
      ScoreMarks.of(set[0].id).links.add(someLink());
      await lead();
      play(set[0]);
      await joinVia(follower, leader, wifi.port);
      await all(follower, 3);
      final s = follower.leaderScore!;
      expect(ScoreInk.of(s.id).on(1), hasLength(1));
      expect(ScoreMarks.of(s.id).links, hasLength(1));
    });

    test('not the ink when it is off', () async {
      draw(set[0]);
      ScoreMarks.of(set[0].id).links.add(someLink());
      await lead(markings: false);
      play(set[0]);
      await joinVia(follower, leader, wifi.port);
      await all(follower, 3);
      final s = follower.leaderScore!;
      expect(ScoreInk.of(s.id).on(1), isEmpty);
      expect(ScoreMarks.of(s.id).links, hasLength(1));
    });

    test('nor notes, bookmarks, rating and tags', () async {
      for (final markings in [true, false]) {
        final s = set[0];
        Library.shared.update(
          s.copyWith(composer: 'Bach', tags: ['Exam'], rating: 2),
        );
        ScoreMarks.of(s.id)
          ..bookmarks.add(
            Bookmark(title: 'Coda', start: 3, color: const Color(0xFFF59E0B)),
          )
          ..notes.add(PracticeNote(page: 1, text: 'Too fast'));
        final sent = await OutgoingScore.of(
          Library.shared.byId(s.id),
          markings: markings,
        );
        final extra = jsonDecode(utf8.decode(sent!.extra.bytes!)) as Map;
        final marks = marksFromJson(-1, (extra['marks'] as Map).cast());
        final score = Score.fromJson({
          'id': -1,
          ...(extra['score'] as Map).cast(),
        });
        expect(score.composer, 'Bach');
        expect(marks.bookmarks.isNotEmpty, markings);
        expect(marks.notes.isNotEmpty, markings);
        expect(score.tags, markings ? ['Exam'] : isEmpty);
        expect(score.rating, markings ? 2 : 0);
      }
    });
  });
}
