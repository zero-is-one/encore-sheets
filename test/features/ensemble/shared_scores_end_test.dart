import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/ensemble/shared/shared_scores.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ensemble_helpers.dart';
import 'shared_helpers.dart';

/// What becomes of shared scores when a session ends.
void main() {
  late Ensemble leader;
  late Ensemble follower;
  late SharedScores store;
  late List<Score> set;

  Ensemble player() =>
      Ensemble.separate(timing: quick, finder: nowhere, store: store);

  setUp(() async {
    await openLibrary();
    set = [
      for (final t in ['One', 'Two']) addScore(t),
    ];
    store = storeOf('player', -1);
    leader = Ensemble.separate(timing: quick, finder: nowhere);
    follower = player();
  });

  tearDown(() async {
    await follower.leave();
    await leader.leave();
    await closeLibrary();
  });

  Future<void> share({required bool keep}) async {
    await leader.lead(reads: EnsembleReads.leaders, keep: keep);
    leader
      ..share(set.first, set)
      ..publish((title: set.first.title, uid: set.first.uid, page: 0));
    await joinVia(follower, leader, leader.port!);
    await until(() => follower.received == (set.length, set.length), 'all');
  }

  /// The player doesn't have the leader's scores themselves.
  void onlyTheLeaderHas() => Library.shared
    ..trashScores([for (final s in Library.shared.scores) s.id])
    ..emptyTrash();

  /// The app is closed and started again.
  Future<SharedScores> restarted() async {
    await AppStorage.flush();
    forgetLoaded();
    final again = storeOf('player', -1);
    await again.load();
    return again;
  }

  List<String> filesLeft() => [
    for (final s in set)
      if (SharedScores.pdfFile(_hash[s.uid]!).existsSync()) s.title,
  ];

  void remember() {
    for (final e in store.sessions.single.entries) {
      _hash[e.uid] = e.hash;
    }
  }

  test('keeping off: removed at the end, and the player is told', () async {
    await share(keep: false);
    remember();
    expect(filesLeft(), ['One', 'Two']);
    final ended = <String>[];
    follower.onEnded = ended.add;
    await leader.leave();
    await until(() => follower.role == EnsembleRole.none);
    final s = store.pending!;
    expect((s.keep, s.removed, s.left, s.ownKept), (false, 2, false, false));
    expect(ended, isEmpty, reason: 'one notice is enough');
    expect(filesLeft(), isEmpty);
    store.acknowledge(s);
    expect(store.sessions, isEmpty);
    expect(Library.shared.scores, hasLength(2));
  });

  test('keeping off: not under the player reading one', () async {
    await share(keep: false);
    remember();
    final reading = follower.leaderScore!;
    store.reading(reading.id, shown: true);
    final gone = <int>[];
    store.onGone = gone.add;
    await follower.leave();
    expect(store.pending?.left, isTrue);
    expect(filesLeft(), ['One']);
    expect(gone, isNot(contains(reading.id)));
    store.reading(reading.id, shown: false);
    expect(filesLeft(), isEmpty);
    expect(gone, contains(reading.id));
  });

  test("the player's own markings come back with the same music", () async {
    draw(set.first);
    await share(keep: false);
    final s = follower.leaderScore!;
    final mine = store.sessions.single.entryFor(s.uid)!.myLayer!;
    draw(s, layer: mine, y: 0.2);
    ScoreMarks.of(s.id)
      ..links.add(someLink('Coda'))
      ..changed();
    await leader.leave();
    await until(() => follower.role == EnsembleRole.none);
    expect(store.pending?.ownKept, isTrue);
    store.acknowledge(store.pending!);

    store = await restarted();
    follower = player();
    await share(keep: false);
    final again = follower.leaderScore!;
    expect(again.id, isNot(s.id));
    // The leader's line once, and the player's own.
    expect([
      for (final i in ScoreInk.of(again.id).on(1)) i.points.first.dy,
    ], unorderedEquals([0.5, 0.2]));
    expect(ScoreMarks.of(again.id).links.single.label, 'Coda');
    // The leader's own score has nothing of it.
    expect(ScoreInk.of(set.first.id).on(1), hasLength(1));
    expect(ScoreMarks.of(set.first.id).links, isEmpty);
  });

  test(
    "the player's own practice notes come back, the leader's once",
    () async {
      ScoreMarks.of(set.first.id)
        ..notes.add(PracticeNote(text: 'Everyone softer', page: 1))
        ..changed();
      await share(keep: false);
      final s = follower.leaderScore!;
      ScoreMarks.of(s.id)
        ..notes.insert(0, PracticeNote(text: 'My bowing'))
        ..changed();
      await leader.leave();
      await until(() => follower.role == EnsembleRole.none);
      expect(store.pending?.ownKept, isTrue);
      store.acknowledge(store.pending!);

      store = await restarted();
      follower = player();
      await share(keep: false);
      expect([
        for (final n in ScoreMarks.of(follower.leaderScore!.id).notes) n.text,
      ], unorderedEquals(['Everyone softer', 'My bowing']));
    },
  );

  test('own markings on one of two scores with the same PDF', () async {
    set = [set.first, addScore('Copy', seed: set.first.id)];
    List<double> mine(Score s) => [
      for (final i in ScoreInk.of(follower.sharedScore(s.uid)!.id).on(1))
        i.points.first.dy,
    ];
    await share(keep: false);
    draw(follower.sharedScore(set.first.uid)!, y: 0.2);
    // Another part of the same music comes once it's marked.
    final late = addScore('Later', seed: set.first.id);
    leader.share(set.first, [...set, late]);
    await until(() => follower.received == (3, 3), 'the last one');
    expect(mine(late), isEmpty);
    draw(follower.sharedScore(set.first.uid)!, y: 0.3);
    await leader.leave();
    await until(() => follower.role == EnsembleRole.none);
    expect(store.pending?.ownKept, isTrue);
    store.acknowledge(store.pending!);

    store = await restarted();
    follower = player();
    await share(keep: false);
    expect(mine(set.first), [0.2, 0.3]);
    expect(mine(set.last), isEmpty);
    draw(follower.sharedScore(set.last.uid)!, y: 0.6);
    await leader.leave();
    await until(() => follower.role == EnsembleRole.none);
    store.acknowledge(store.pending!);

    store = await restarted();
    follower = player();
    await share(keep: false);
    expect(mine(set.first), [0.2, 0.3]);
    expect(mine(set.last), [0.6]);
  });

  test('keeping on: the player is asked, and keeps them', () async {
    draw(set.first);
    await share(keep: true);
    remember();
    final s = follower.leaderScore!;
    draw(s, y: 0.2);
    final pdf = bytesOf(s);
    onlyTheLeaderHas();
    await leader.leave();
    await until(() => store.pending != null);
    expect(store.pending!.keep, isTrue);
    expect(store.pending!.entries, hasLength(2));
    final to = await store.keepAll(store.pending!);
    expect(store.pending, isNull);
    expect(store.sessions, isEmpty);
    expect(filesLeft(), isEmpty);
    final kept = Library.shared.byId(to[s.id]!);
    expect(kept.title, 'One');
    expect(bytesOf(kept), pdf);
    expect(ScoreInk.of(kept.id).on(1), hasLength(2));
    expect({for (final s in Library.shared.scores) s.title}, {'One', 'Two'});
  });

  test('keeping on: what is drawn while the others are copied', () async {
    await share(keep: true);
    final s = follower.leaderScore!;
    store.reading(s.id, shown: true);
    onlyTheLeaderHas();
    await leader.leave();
    await until(() => store.pending != null);
    final library = Library.shared;
    var drawn = false;
    void other() {
      if (drawn || library.scores.every((s) => s.title != 'Two')) return;
      drawn = true;
      draw(s);
    }

    library.addListener(other);
    addTearDown(() => library.removeListener(other));
    final to = await store.keepAll(store.pending!);
    expect(drawn, isTrue);
    expect(ScoreInk.of(to[s.id]!).on(1), hasLength(1));
    store.reading(s.id, shown: false);
    expect(store.sessions, isEmpty);
  });

  test('keeping on: an older version still open is not kept too', () async {
    await share(keep: true);
    final old = follower.leaderScore!;
    store.reading(old.id, shown: true);
    draw(set.first);
    Library.bumpRevision(set.first.id);
    leader
      ..share(set.first, set)
      ..publish((title: set.first.title, uid: set.first.uid, page: 0));
    await until(() => follower.sharedScore(old.uid)?.id != old.id, 'new ink');
    final now = follower.sharedScore(old.uid)!;
    onlyTheLeaderHas();
    await leader.leave();
    await until(() => store.pending != null);
    final to = await store.keepAll(store.pending!);
    expect(Library.shared.scores, hasLength(2));
    expect(to[old.id], to[now.id]);
    expect(store.keptAs(old.id), to[now.id]);
    expect(ScoreInk.of(to[now.id]!).on(1), hasLength(1));
    store.reading(old.id, shown: false);
    expect(store.sessions, isEmpty);
  });

  test('keeping a score and importing a PDF use distinct files', () async {
    await share(keep: true);
    final shared = follower.leaderScore!;
    final original = bytesOf(shared);
    onlyTheLeaderHas();
    await follower.leave();
    final keeping = store.keepAll(store.pending!);
    // Let the duplicate check finish while the file copy is still pending.
    await Future<void>.microtask(() {});
    final other = pdfOf(6000, 123);
    final imported = await Library.shared.importPdf(
      other,
      fileName: 'Other.pdf',
      pages: 1,
    );
    final kept = Library.shared.byId((await keeping)[shared.id]!);
    expect(kept.id, isNot(imported.id));
    expect(bytesOf(kept), original);
    expect(bytesOf(imported), other);
  });

  test('keeping on: Remove removes them', () async {
    await share(keep: true);
    remember();
    onlyTheLeaderHas();
    await follower.leave();
    store.removeAll(store.pending!);
    expect(store.sessions, isEmpty);
    expect(filesLeft(), isEmpty);
    expect(Library.shared.scores, isEmpty);
  });

  test("the player's own copy is never touched or doubled", () async {
    draw(set.first);
    await share(keep: true);
    draw(follower.leaderScore!, y: 0.2);
    // Theirs: the first has another uid but the same PDF, the second the
    // same uid.
    final theirs = addScore('My One', seed: set.first.id);
    draw(theirs, y: 0.9);
    Library.shared
      ..trashScores([set.first.id])
      ..emptyTrash();
    await leader.leave();
    await until(() => store.pending != null);
    final to = await store.keepAll(store.pending!);
    expect(to.values, unorderedEquals([theirs.id, set.last.id]));
    expect(Library.shared.scores, hasLength(2));
    expect(
      [for (final i in ScoreInk.of(theirs.id).on(1)) i.points.first.dy],
      [0.9],
    );
  });

  test(
    'app closed before the end, keeping on: asked at the next start',
    () async {
      await share(keep: true);
      expect(store.pending, isNull);
      final id = follower.leaderScore!.id;
      final again = await restarted();
      expect(again.pending?.entries, hasLength(2));
      expect(bytesOf(again.scoreById(id)!), bytesOf(set.first));
    },
  );

  test('app closed before the end, keeping off: removed and told', () async {
    await share(keep: false);
    remember();
    final reading = follower.leaderScore!;
    store.reading(reading.id, shown: true);
    final again = await restarted();
    expect(again.pending?.removed, 2);
    expect(filesLeft(), isEmpty);
    // Told once.
    again.acknowledge(again.pending!);
    expect((await restarted()).pending, isNull);
  });

  test('app closed, then back in the same session: nothing to fetch', () async {
    await share(keep: true);
    final id = follower.leaderScore!.id;
    final port = leader.port!;
    final again = await restarted();
    final back = Ensemble.separate(
      timing: quick,
      finder: nowhere,
      store: again,
    );
    addTearDown(back.leave);
    await joinVia(back, leader, port);
    expect(again.pending, isNull);
    await until(() => back.received == (2, 2));
    expect(back.leaderScore?.id, id);
    await back.leave();
  });

  test('a session that shared nothing only says it ended', () async {
    await leader.lead();
    await joinVia(follower, leader, leader.port!);
    final ended = <String>[];
    follower.onEnded = ended.add;
    await leader.leave();
    await until(() => ended.isNotEmpty);
    expect(store.pending, isNull);
  });

  test("the player's own markings come along when the question at the end "
      'went unanswered', () async {
    draw(set.first);
    await share(keep: true);
    final s = follower.leaderScore!;
    draw(s, layer: store.sessions.single.entryFor(s.uid)!.myLayer!, y: 0.2);
    await leader.leave();
    await until(() => follower.role == EnsembleRole.none);

    store = await restarted();
    follower = player();
    await share(keep: true);
    final again = follower.leaderScore!;
    expect(again.id, isNot(s.id));
    expect([
      for (final i in ScoreInk.of(again.id).on(1)) i.points.first.dy,
    ], unorderedEquals([0.5, 0.2]));
  });
}

final _hash = <String, String>{};
