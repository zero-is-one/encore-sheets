import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/features/reader/annotation/layers/annotation_layer.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_folder.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_peer.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/model/sync_event.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/peer_memory.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:encore_sheets/features/sync/ui/sync_prefs.dart';
import 'package:flutter_test/flutter_test.dart';

import '../cloud/cloud_peer_test.dart' show FakeDrive;

class Prompter implements SyncPrompter {
  Prompter({this.ok = true, this.meanwhile});

  final bool ok;

  /// Happens while it asks.
  final void Function()? meanwhile;
  final warned = <SyncWarning>[];

  @override
  Future<bool> confirm(SyncWarning w) async {
    warned.add(w);
    meanwhile?.call();
    return ok || w.kind == SyncWarningKind.newFolder;
  }
}

/// A folder that fails, or is written by someone else, at a chosen moment.
class MovingDrive extends FakeDrive {
  /// Run before the library is written next.
  Future<void> Function()? beforeLibrary;

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) async {
    if (path == CloudFolder.library) {
      final f = beforeLibrary;
      beforeLibrary = null;
      await f?.call();
    }
    return super.write(path, bytes, ifRev: ifRev);
  }
}

/// A folder whose sync is stopped by the user after its [stopAt]th step.
class StoppedDrive extends FakeDrive {
  int stopAt = 0;

  void _step() {
    if (--stopAt == 0) SyncSession.current!.cancel();
  }

  @override
  Future<String> upload(String path, File source) {
    _step();
    return super.upload(path, source);
  }

  @override
  Future<void> move(String from, String to) {
    _step();
    return super.move(from, to);
  }
}

/// A folder whose connection goes once: right after the library arrived.
class LostDrive extends FakeDrive {
  bool losing = false;

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) async {
    final rev = await super.write(path, bytes, ifRev: ifRev);
    if (path == CloudFolder.library && losing) {
      losing = false;
      throw const DriveError(DriveProblem.unreachable);
    }
    return rev;
  }
}

Map<String, Object?> pen(double x) => {
  'k': 'pen',
  'l': 0,
  'c': 4278190080,
  'w': 2.0,
  'p': [x, x, x + .05, x],
};

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('encore-session-'));

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  /// This process becomes device [name].
  Future<void> on(String name) async {
    await AppStorage.flush();
    AppStorage.reset();
    await AppStorage.init(dir: Directory('${tmp.path}/$name')..createSync());
    await Library.load();
    SectionStamper.install();
  }

  Future<void> import([int seed = 251]) => Library.shared.importPdf(
    Uint8List.fromList(List.generate(2000, (i) => i % seed)),
    fileName: 'Piece $seed.pdf',
    pages: 3,
  );

  int id() => Library.shared.scores.single.id;

  Future<void> draw(Map<String, Object?> ink) async {
    AppStorage.write('ink/${id()}', {
      ...?AppStorage.read('ink/${id()}'),
      ...ink,
    });
    await AppStorage.flush();
  }

  /// Dates this device's markings [day] December, as a wrong clock might.
  Future<void> dated(int day) async {
    Library.shared.stampSections(id(), {
      ScoreSection.annotations,
    }, DateTime.utc(2026, 12, day));
    await AppStorage.flush();
  }

  /// How many marks page [p] has, by whether they're on a kept layer.
  (int, int) marks(int p) {
    final ink = AppStorage.read('ink/${id()}') ?? const {};
    final items = (ink['$p'] as List?) ?? const [];
    final kept = items
        .where((i) => AnnotationLayer.isKept((i as Map)['l'] as int))
        .length;
    return (items.length - kept, kept);
  }

  CloudPeer cloud(SyncDrive drive) =>
      CloudPeer(drive, id: 'folder', name: 'Folder');

  Future<SyncSession> sync(
    SyncPeer peer, {
    Prompter? prompter,
    SyncOptions? options,
  }) async {
    final s = SyncSession(peer, options ?? SyncRules.defaults(SyncMode.cloud));
    addTearDown(s.dispose);
    await s.prepare();
    expect(s.failure, isNull);
    await s.run(prompter ?? Prompter());
    return s;
  }

  Future<int> left(SyncDrive drive) async {
    final s = SyncSession(cloud(drive), SyncRules.defaults(SyncMode.cloud));
    addTearDown(s.dispose);
    await s.prepare();
    return s.preview!.changes;
  }

  test('three devices through one cloud folder keep every mark', () async {
    final drive = FakeDrive();
    await on('a');
    await import();
    await draw({
      '0': [pen(.1)],
      '1': [pen(.2)],
    });
    expect((await sync(cloud(drive))).phase, SyncPhase.done);
    for (final d in ['b', 'c']) {
      await on(d);
      await sync(cloud(drive));
      expect(marks(0), (1, 0));
    }

    // All three mark; b's clock is far behind.
    await on('a');
    await draw({
      '0': [pen(.1), pen(.3)],
    });
    await on('b');
    await draw({
      '0': [pen(.1), pen(.4)],
    });
    await dated(1);
    await on('c');
    await draw({
      '1': [pen(.2), pen(.5)],
    });

    await on('a');
    expect((await sync(cloud(drive))).report!.kept, 0);
    await on('b');
    final s = await sync(cloud(drive));
    expect(s.report!.kept, 1);
    expect(s.log.singleWhere((e) => e.kind == SyncEventKind.keptInk).count, 1);
    expect(marks(0), (2, 2));
    // The layer starts out hidden.
    final layers = AnnotationLayer.listFromJson(AppStorage.readInkLayers(id()));
    expect(layers.single.visible, isFalse);
    expect(await left(drive), 0);
    await on('c');
    expect((await sync(cloud(drive))).report!.kept, 0);
    for (final d in ['a', 'b', 'c']) {
      await on(d);
      await sync(cloud(drive));
      expect(marks(0), (2, 2), reason: d);
      expect(marks(1), (2, 0), reason: d);
      expect(await left(drive), 0);
    }
  });

  test('a wrong clock doesn\'t bring old marks back', () async {
    final drive = FakeDrive();
    await on('a');
    await import();
    await draw({
      '0': [pen(.1)],
    });
    await dated(30);
    await sync(cloud(drive));
    await on('b');
    await sync(cloud(drive));
    await draw({'0': <Object?>[]});
    await dated(2);
    await sync(cloud(drive));
    await on('a');
    final s = await sync(cloud(drive));
    expect(s.report!.kept, 0);
    expect(marks(0), (0, 0));
  });

  test('the folder changed while syncing: merged again, one layer', () async {
    final drive = MovingDrive();
    await on('a');
    await import();
    await draw({
      '0': [pen(.1)],
    });
    await sync(cloud(drive));
    await on('b');
    await sync(cloud(drive));
    await draw({
      '0': [pen(.1), pen(.4)],
    });
    await on('a');
    await draw({
      '0': [pen(.1), pen(.3)],
    });
    await sync(cloud(drive));

    await on('b');
    drive.beforeLibrary = () async {
      // Another device writes it just then.
      final other = cloud(drive);
      await other.snapshot((_) {}, (_, _) {});
      await other.apply(SidePlan(), (_) => null, (_) {}, (_, _) {});
    };
    final s = await sync(cloud(drive));
    expect(s.phase, SyncPhase.done);
    expect(s.log.map((e) => e.kind), contains(SyncEventKind.retrying));
    expect(marks(0), (2, 2));
    expect(await left(drive), 0);
  });

  test('a score edited here while the sync sends its own keeps the edit, '
      'with what came for it', () async {
    final drive = MovingDrive();
    await on('a');
    await import();
    await draw({
      '0': [pen(.1)],
    });
    await sync(cloud(drive));
    await on('b');
    await sync(cloud(drive));
    await draw({
      '0': [pen(.1), pen(.4)],
    });
    Library.shared.update(Library.shared.scores.single.copyWith(title: 'B'));
    await sync(cloud(drive));
    await on('a');
    final mine = id();
    await import(200);
    drive.beforeLibrary = () async {
      AppStorage.write('ink/$mine', {
        '0': [pen(.1), pen(.3)],
      });
      final lib = Library.shared;
      lib.update(lib.byId(mine).copyWith(title: 'A'));
    };
    final s = await sync(cloud(drive));
    expect(s.phase, SyncPhase.done);
    expect(s.report!.there, greaterThan(0));
    expect(Library.shared.byId(mine).title, 'A');
    final ink = AppStorage.read('ink/$mine')!['0']! as List;
    expect(
      {for (final i in ink) ((i as Map)['p'] as List).first},
      {.1, .3, .4},
    );
    expect(await left(drive), 0);
  });

  test('a sync that fails halfway remembers nothing new', () async {
    final drive = MovingDrive();
    await on('a');
    await import();
    await draw({
      '0': [pen(.1)],
    });
    await sync(cloud(drive));
    final before = PeerMemory.of('folder')!;
    await draw({
      '0': [pen(.1), pen(.3)],
    });
    drive.beforeLibrary = () async => throw const SocketException('gone');
    expect((await sync(cloud(drive))).phase, SyncPhase.failed);
    final after = PeerMemory.of('folder')!;
    expect(after.mark, before.mark);
    expect(after.memory.sameAs(before.memory), isTrue);
    expect((await sync(cloud(drive))).phase, SyncPhase.done);
    await on('b');
    await sync(cloud(drive));
    expect(marks(0), (2, 0));
  });

  test('undoing a change after a sync that stopped once it was sent', () async {
    final drive = LostDrive();
    await on('a');
    await import();
    await draw({
      '0': [pen(.1)],
      '1': [pen(.2)],
    });
    void title(String t) =>
        Library.shared.update(Library.shared.scores.single.copyWith(title: t));
    title('Before');
    await sync(cloud(drive));
    title('Changed');
    await draw({
      '0': [pen(.1), pen(.3)],
    });
    drive.losing = true;
    expect((await sync(cloud(drive))).phase, SyncPhase.failed);

    // Only what was sent isn't known any more.
    final known = PeerMemory.of('folder')!;
    final uid = Library.shared.scores.single.uid;
    final details = ScoreSection.details.name;
    expect(known.memory.part(uid, details), isNotNull);
    final sent = known.sent!.memory;
    expect(sent.part(uid, details), isNull);
    expect(sent.inkWas(uid, '0'), isNull);
    expect(sent.inkWas(uid, '1'), known.memory.inkWas(uid, '1'));
    final document = ScoreSection.document.name;
    expect(sent.part(uid, document), known.memory.part(uid, document));

    title('Before');
    await draw({
      '0': [pen(.1)],
    });
    expect((await sync(cloud(drive))).phase, SyncPhase.done);
    expect(PeerMemory.of('folder')!.sent, isNull);
    expect(Library.shared.scores.single.title, 'Before');
    expect(marks(0).$1, 1);
    await on('b');
    await sync(cloud(drive));
    expect(Library.shared.scores.single.title, 'Before');
    expect(marks(0).$1, 1);
  });

  test('a cancelled sync can be tried again', () async {
    await on('a');
    final s = SyncSession(
      cloud(FakeDrive()),
      SyncRules.defaults(SyncMode.cloud),
    );
    addTearDown(s.dispose);
    s.cancel();
    await s.prepare();
    expect(s.phase, SyncPhase.ready);
  });

  test('the running sync can be stopped from outside its screen', () async {
    final drive = FakeDrive();
    await on('a');
    await import();
    final s = await sync(
      cloud(drive),
      prompter: Prompter(meanwhile: () => SyncSession.current!.cancel()),
    );
    expect(s.phase, SyncPhase.cancelled);
    expect(drive.files, isEmpty);
    expect(SyncSession.current, isNull);
  });

  test('stopping while files are sent sends no more of them', () async {
    final drive = StoppedDrive();
    await on('a');
    for (final seed in [251, 250, 249]) {
      await import(seed);
    }
    Iterable<String> pdfs() => drive.files.keys.where((f) => f.endsWith('pdf'));
    drive.stopAt = 2;
    expect((await sync(cloud(drive))).phase, SyncPhase.cancelled);
    expect(pdfs(), hasLength(2));
    expect(drive.files, isNot(contains(CloudFolder.library)));

    // Stopped while they get their names: what's there can be used.
    drive.stopAt = 3 + 1;
    expect((await sync(cloud(drive))).phase, SyncPhase.cancelled);
    expect(pdfs().where(CloudFolder.isBeside), hasLength(2));
    await on('b');
    expect((await sync(cloud(drive))).phase, SyncPhase.done);
    expect(Library.shared.scores, hasLength(3));
    await on('a');
    expect((await sync(cloud(drive))).phase, SyncPhase.done);
  });

  test('a library put back from before is not taken for edits', () async {
    final drive = FakeDrive();
    await on('a');
    await import();
    await draw({
      '0': [pen(.1)],
    });
    await sync(cloud(drive));
    await on('b');
    await sync(cloud(drive));
    await on('a');
    await Library.close();
    AppStorage.reset();
    void copy(String from, String to) {
      for (final f in Directory(
        '${tmp.path}/$from',
      ).listSync(recursive: true)) {
        if (f is! File) continue;
        final dest = File(
          f.path.replaceFirst('${tmp.path}/$from', '${tmp.path}/$to'),
        );
        dest.parent.createSync(recursive: true);
        f.copySync(dest.path);
      }
    }

    copy('a', 'backup');
    await on('a');
    // Two more marks, synced.
    await draw({
      '0': [pen(.1), pen(.3), pen(.5)],
    });
    await sync(cloud(drive));
    expect(PeerMemory.of('folder'), isNotNull);

    // The old library comes back; what's remembered stays this device's.
    await Library.close();
    AppStorage.reset();
    final record = File('${tmp.path}/a/library/sync_memory.json');
    final kept = record.readAsBytesSync();
    Directory('${tmp.path}/a').deleteSync(recursive: true);
    copy('backup', 'a');
    record.writeAsBytesSync(kept);
    await on('a');
    expect(marks(0), (1, 0));
    expect(PeerMemory.of('folder'), isNull);
    await sync(cloud(drive));
    expect(marks(0), (3, 0));
    await on('b');
    await sync(cloud(drive));
    expect(marks(0), (3, 0));
  });

  test('restoring a backup from before the last sync forgets it', () async {
    final drive = FakeDrive();
    await on('a');
    await import();
    await draw({
      '0': [pen(.1)],
    });
    await sync(cloud(drive));
    final before = await Backups.create(full: true);
    await draw({
      '0': [pen(.1), pen(.3)],
    });
    await sync(cloud(drive));
    final after = await Backups.create(full: true);

    Future<void> restore(Uint8List zip) async {
      await Backups.restore(zip);
      await Library.load();
    }

    // Made after the last sync: the library still comes from it.
    await restore(after);
    expect(PeerMemory.of('folder'), isNotNull);
    await restore(before);
    expect(marks(0), (1, 0));
    expect(PeerMemory.of('folder'), isNull);
    await sync(cloud(drive));
    expect(marks(0), (2, 0));
    expect(await left(drive), 0);
  });

  test('a folder put back, or written by an older app, forgets', () async {
    final drive = FakeDrive();
    await on('a');
    await import();
    await draw({
      '0': [pen(.1)],
    });
    await sync(cloud(drive));
    final old = {...drive.files};
    await draw({
      '0': [pen(.1), pen(.3)],
    });
    await sync(cloud(drive));
    final peer = cloud(drive);
    final mark = PeerMemory.of('folder')!.mark;
    await peer.snapshot((_) {}, (_, _) {});
    expect(peer.follows(mark), isTrue);

    drive.files
      ..clear()
      ..addAll(old);
    await peer.snapshot((_) {}, (_, _) {});
    expect(peer.follows(mark), isFalse);
    await sync(cloud(drive));
    expect(marks(0), (2, 0));
    expect(await left(drive), 0);
  });

  group('one-way', () {
    const toOther = SyncOptions(direction: SyncDirection.toOther);

    test('asks once before newer markings are replaced', () async {
      final drive = FakeDrive();
      await on('a');
      await import();
      await draw({
        '0': [pen(.1)],
      });
      await sync(cloud(drive));
      await on('b');
      await sync(cloud(drive));
      await draw({
        '0': [pen(.1), pen(.4)],
      });
      await sync(cloud(drive));

      await on('a');
      final no = Prompter(ok: false);
      final s = await sync(cloud(drive), prompter: no, options: toOther);
      expect(s.phase, SyncPhase.cancelled);
      final w = no.warned.single;
      expect(w.kind, SyncWarningKind.replacedInk);
      expect((w.side, w.count), (SyncSide.there, 1));
      await on('b');
      expect(await left(drive), 0);

      await on('a');
      final yes = Prompter();
      final t = await sync(cloud(drive), prompter: yes, options: toOther);
      expect(t.phase, SyncPhase.done);
      expect(yes.warned, hasLength(1));
      // Remembered, so a two-way sync has nothing to do.
      expect(await left(drive), 0);
    });
  });

  test('the cloud folder is the same whichever library is shown', () async {
    await on('a');
    SyncPrefs.load().folder = const FolderChoice(account: 'x', path: '/Sync');
    final second = Library.shared.addLibrary('Band');
    expect(Library.shared.current, second.uid);
    expect(SyncPrefs.load().folder?.path, '/Sync');

    // Saved for each library by an earlier version.
    Map<String, Object?> at(String path) => {'account': 'x', 'path': path};
    AppStorage.write('sync_options', {
      'folders': {
        'other': at('/Other'),
        '': at('/Sync'),
        second.uid: at('/Band'),
      },
    });
    expect(SyncPrefs.load().folder?.path, '/Sync');
    AppStorage.write('sync_options', {
      'folders': {'other': at('/Other'), second.uid: at('/Band')},
    });
    expect(SyncPrefs.load().folder?.path, '/Band');
    Library.shared.switchLibrary('');
    expect(SyncPrefs.load().folder?.path, '/Band');
  });

  test('saved sync settings of older versions never do more unasked', () async {
    await on('a');
    SyncOptions saved(SyncMode m, Map<String, Object?> j) {
      AppStorage.write('sync_options', {m.name: j});
      final o = SyncPrefs.load().options(m);
      // Kept as they are from then on.
      expect(
        SyncOptions.fromJson(o.toJson(), base: SyncRules.defaults(m)).toJson(),
        o.toJson(),
      );
      return o;
    }

    final fresh = SyncPrefs.load().options(SyncMode.device);
    expect((fresh.direction, fresh.doesMore), (SyncDirection.twoWay, false));

    // The same as before.
    for (final (direction, rule) in [
      ('twoWay', 'newest'),
      ('toOther', 'alwaysThis'),
      ('toThis', 'alwaysOther'),
    ]) {
      final o = saved(SyncMode.cloud, {'direction': direction, 'rule': rule});
      expect(o.direction.name, direction);
      expect((o.delete, o.audio, o.doesMore), (true, true, false));
    }
    final parts = saved(SyncMode.device, {
      'rule': 'newest',
      'delete': false,
      'annotations': false,
      'audio': 'noTransfer',
    });
    expect((parts.delete, parts.annotations), (false, false));
    expect((parts.audio, parts.doesMore), (false, false));

    // More than before: asked about, and nothing deleted that wasn't.
    for (final (direction, rule, deletes) in [
      ('twoWay', 'ask', false),
      ('twoWay', 'onlyNew', false),
      ('twoWay', 'onlyNewAsk', false),
      ('twoWay', 'alwaysThis', true),
      ('toThis', 'newest', true),
      ('toThis', 'ask', false),
      ('toOther', 'onlyNew', false),
    ]) {
      final o = saved(SyncMode.device, {'direction': direction, 'rule': rule});
      expect((o.delete, o.doesMore), (deletes, true), reason: rule);
    }
    for (final part in ['addNew', 'details', 'midi', 'groups', 'notes']) {
      expect(saved(SyncMode.cloud, {part: false}).doesMore, isTrue);
    }

    // A backup only adds what's new or newer.
    for (final rule in ['newest', 'alwaysOther']) {
      final o = saved(SyncMode.backup, {
        'direction': 'toThis',
        'rule': rule,
        'delete': true,
      });
      expect((o.merges, o.mirrors, o.delete), (true, false, false));
      expect(o.doesMore, isFalse);
    }
    expect(saved(SyncMode.backup, {'rule': 'onlyNew'}).doesMore, isTrue);
  });
}
