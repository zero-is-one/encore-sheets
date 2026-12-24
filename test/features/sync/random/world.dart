import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/paper/own_papers.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/shared_layers.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/custom_stamps.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_folder.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_peer.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:encore_sheets/features/sync/local/fingerprints.dart';
import 'package:encore_sheets/features/sync/local/library_snapshot.dart';
import 'package:encore_sheets/features/sync/local/score_sections.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/local/stamp_sync.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';

import '../cloud/cloud_peer_test.dart' show FakeDrive;
import 'direct_peer.dart';
import 'facts.dart';
import 'ledger.dart';

/// Several devices, in one process one at a time, and the folder they sync
/// through. What their users do is in `acts.dart`.
class World {
  World(this.tmp, this.devices);

  final Directory tmp;
  final int devices;
  final drive = CutDrive();
  final ledger = Ledger();
  final log = <String>[];

  /// The device in use; -1 for none yet.
  int now = -1;

  /// What each device has, and which acts it heard of; the folder last.
  late final has = [for (var i = 0; i <= devices; i++) <String, String>{}];
  late final heard = [for (var i = 0; i <= devices; i++) <int>{}];
  int get folder => devices;

  /// PDF hash → the music on each page.
  final music = <String, List<int>>{};
  int _count = 0;

  /// A number nothing has had yet.
  int next() => ++_count;

  Library get lib => Library.shared;

  /// The process becomes device [d].
  Future<void> on(int d) async {
    if (now == d) return;
    if (now >= 0) await close();
    AppStorage.reset();
    ScoreMarks.clearCache();
    ScoreInk.clearCache();
    SharedLayers.reset();
    await AppStorage.init(dir: Directory('${tmp.path}/d$d')..createSync());
    if (AppStorage.read('prefs') case final j?) {
      SharedLayers.fromJson(j);
    } else {
      PrefsStore.save();
    }
    CustomStamps.shared.reload();
    OwnPapers.shared.reload();
    AudioLibrary.reload();
    await Library.load();
    MidiHub.shared.load();
    SectionStamper.install();
    now = d;
  }

  Future<void> close() async {
    await AppStorage.flush();
    await Library.close();
  }

  Future<Snapshot> look() async {
    await AppStorage.flush();
    return snapshotOf(
      lib,
      SectionReader(const StorageDocs(), Fingerprints.load().of, StampMapper()),
    );
  }

  Facts _facts(Snapshot s) => factsOf(s, (hash) => music[hash]);

  /// Notes what the user changed on the device in use.
  Future<void> note(String what) async {
    final after = _facts(await look());
    ledger.note(has[now], after, heard[now], what);
    has[now] = after;
    log.add('d$now $what');
  }

  /// A PDF with [pages], by the music on each.
  Uint8List pdfOf(List<int> pages) {
    final bytes = utf8.encode('PDF ${pages.join(',')}');
    music[hashBytes(bytes)] = [...pages];
    return bytes;
  }

  List<int> musicOf(Score s, Snapshot snap) =>
      musicOn(snap, s.uid, (hash) => music[hash]);

  Snapshot folderSnapshot() {
    final f = drive.files[CloudFolder.library];
    if (f == null) return Snapshot();
    final j = jsonDecode(utf8.decode(f.bytes)) as Map;
    return Snapshot.fromJson((j['library']! as Map).cast());
  }

  /// Syncs the device in use with [other], or the folder. Returns how many
  /// changes it made. The connection goes after [writes] to the folder.
  Future<int> sync({int? other, int? writes, bool lands = false}) async {
    final (me, them) = (now, other ?? folder);
    final to = other == null ? 'folder' : 'd$other';
    drive
      ..left = writes
      ..lands = lands;
    String? rev() => drive.files[CloudFolder.library]?.rev;
    final before = rev();
    final s = SyncSession(
      other == null
          ? CloudPeer(drive, id: 'folder', name: 'Folder')
          : DirectPeer(this, me, other),
      const SyncOptions(),
      local: SwitchedSide(),
    );
    var changes = 0;
    try {
      await s.prepare();
      if (s.phase == SyncPhase.ready && !s.upToDate) {
        await s.run(Yes());
        changes = (s.report?.here ?? 0) + (s.report?.there ?? 0);
      }
    } finally {
      s.dispose();
    }
    final cut = drive.dead;
    drive
      ..left = null
      ..dead = false;
    log.add(
      'd$me sync with $to: ${s.phase.name}, $changes${cut ? ' CUT' : ''}',
    );
    final failure = s.failure;
    if (failure != null && !cut) {
      throw Wrong('FAILED ${failure.runtimeType}', '$failure');
    }
    if (s.phase == SyncPhase.cancelled) throw Wrong('CANCELLED', 'd$me, $to');
    has[me] = _facts(await look());
    if (other == null) {
      has[them] = _facts(folderSnapshot());
    } else {
      await on(other);
      has[them] = _facts(await look());
      await on(me);
    }
    if (failure == null || rev() != before) _tell(me, them);
    if (failure == null) {
      _tell(them, me);
      sameFacts('d$me', has[me], to, has[them]);
    }
    for (final side in {me, them}) {
      ledger.check(has[side], heard[side]);
    }
    return changes;
  }

  /// Side [to] hears of what side [from] heard of; but of a thing that's gone
  /// there only that, if it had it: what was changed in it before isn't sent
  /// along with a deletion.
  void _tell(int from, int to) {
    final known = {for (final id in heard[to]) holderOf(ledger.acts[id].fact)};
    heard[to].addAll([
      for (final id in heard[from])
        if (ledger.acts[id].fact case final fact)
          if (holderOf(fact) case final holder
              when has[from].containsKey(holder) ||
                  has[to].containsKey(holder) ||
                  fact == holder && known.contains(holder))
            id,
    ]);
  }

  /// All sync until nothing changes any more: then all have the same.
  Future<void> settle({required bool direct}) async {
    log.add('--');
    for (var round = 0; ; round++) {
      var changes = 0;
      for (var d = direct ? 1 : 0; d < devices; d++) {
        await on(d);
        changes += await sync(other: direct ? 0 : null);
      }
      if (changes == 0) break;
      if (round == 4) throw Wrong('NEVER ENDS', '$changes changes again');
    }
    for (var d = 1; d < devices; d++) {
      sameFacts('d0', has[0], 'd$d', has[d]);
    }
    for (var d = 0; d < devices; d++) {
      await on(d);
      _whole(d);
    }
  }

  /// Everything on device [d] can be opened, and is in a place it has.
  void _whole(int d) {
    for (final s in lib.scores) {
      if (Library.isMissing(s)) throw Wrong('NO PDF', 'd$d ${s.title}');
      if (s.isItem && lib.parentOf(s) == null) {
        throw Wrong('NO BOOK', 'd$d ${s.title}');
      }
      for (final l in s.libraries) {
        if (lib.libraryByUid(l) == null) {
          throw Wrong('NO LIBRARY', 'd$d ${s.title} is in $l');
        }
      }
      for (final e in s.categories.entries) {
        final c = [for (final l in lib.libraries) ...l.categories]
            .where((c) => c.uid == e.key)
            .firstOrNull;
        for (final v in e.value) {
          if (c?.valueLike(v) == null) {
            throw Wrong('NO VALUE', 'd$d ${s.title}: $v in ${c?.name}');
          }
        }
      }
    }
    for (final l in lib.setlists) {
      if (l.library.isNotEmpty && lib.libraryByUid(l.library) == null) {
        throw Wrong('NO LIBRARY', 'd$d setlist ${l.name} is in ${l.library}');
      }
      if (l.waiting.values.any(lib.idsByUid.containsKey)) {
        throw Wrong('STILL WAITS', 'd$d ${l.name}');
      }
    }
  }
}

/// [FakeDrive] whose connection goes after so many writes ([left]); with
/// [lands], the last one arrived all the same.
class CutDrive extends FakeDrive {
  bool lands = false;
  bool dead = false;

  void _alive() {
    if (dead) throw const DriveError(DriveProblem.unreachable);
  }

  Future<T> _write<T>(Future<T> Function() write) async {
    _alive();
    if (left != 0) return write();
    dead = true;
    left = null;
    if (lands) await write();
    throw const DriveError(DriveProblem.unreachable);
  }

  @override
  Future<DriveItem?> stat(String path) async {
    _alive();
    return super.stat(path);
  }

  @override
  Future<({Uint8List bytes, String rev})?> read(String path) async {
    _alive();
    return super.read(path);
  }

  @override
  Future<void> download(String path, File dest) async {
    _alive();
    return super.download(path, dest);
  }

  @override
  Future<String> write(String path, Uint8List bytes, {String? ifRev}) =>
      _write(() => super.write(path, bytes, ifRev: ifRev));

  @override
  Future<void> delete(String path) => _write(() => super.delete(path));

  @override
  Future<void> move(String from, String to) =>
      _write(() => super.move(from, to));
}

/// Says yes to every warning.
class Yes implements SyncPrompter {
  @override
  Future<bool> confirm(SyncWarning w) async => true;
}

/// One of [all], the same for the same [n].
T? pick<T>(List<T> all, int n) => all.isEmpty ? null : all[n % all.length];

/// Between 0 and [most], both included.
int upTo(Random r, int most) => r.nextInt(most + 1);
