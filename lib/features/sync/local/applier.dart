import 'dart:io';

import '../../../core/device_name.dart';
import '../../../core/library/library.dart';
import '../../../core/library/pdf_sources.dart';
import '../../../core/midi/midi_message.dart';
import '../../../core/models/music_library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/score_category.dart';
import '../../../core/models/score_section.dart';
import '../../../core/models/setlist.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/replace_file.dart';
import '../../import/paper/own_papers.dart';
import '../../import/paper/paper.dart';
import '../../midi/midi_hub.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/annotation/layers/annotation_layer.dart';
import '../../reader/annotation/layers/shared_layers.dart';
import '../../reader/marks/button_score.dart';
import '../../reader/marks/score_marks.dart';
import '../../reader/practice/practice_tools.dart';
import '../../reader/settings/prefs_store.dart';
import '../../trash/earlier_version_actions.dart';
import '../engine/hold_pages.dart';
import '../engine/ink_merge.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';
import 'fingerprints.dart';
import 'score_sections.dart';
import 'section_stamper.dart';
import 'stamp_sync.dart';

part 'applier_parts.dart';
part 'applier_trashed.dart';

/// A file sync can put in the library: received (staged) or already here.
typedef FileSource = File? Function(String hash);

/// Makes a [SidePlan]'s changes in this device's library: scores and their
/// parts, the Trash, setlists, libraries and blank papers. A snapshot is kept first;
/// every change keeps the time it was made on the other side.
class LocalApplier {
  LocalApplier({required this.files, required this.fingerprints, this.onEvent});

  /// Where the files the changes need come from.
  final FileSource files;
  final Fingerprints fingerprints;
  final void Function(SyncEvent e)? onEvent;

  final StampMapper _stamps = StampMapper();
  bool _midiChanged = false;

  /// Ids for the new scores ([LibrarySync.holdScoreIds]).
  List<int> _newIds = const [];

  /// What's put in of each score ([_partsOf]).
  final _parts = <PutScore, Map<ScoreSection, SectionValue>>{};

  /// Scores that came back over a copy in the Trash with other pages, by
  /// uid: whether they got the ones sent.
  final _pagesTaken = <String, bool>{};

  /// Scores whose practice settings or track were written.
  final _practice = <int>{};

  /// The files this plan puts somewhere (received or here), by hash, and those of them that were in
  /// the library but had to make way for another (see [_setAside]).
  Set<String> _needed = const {};
  final _aside = <String, File>{};
  Directory? _asideDir;

  /// Applies [plan]. Returns how many scores, setlists, libraries and
  /// papers changed.
  Future<int> apply(SidePlan plan) async {
    if (plan.isEmpty) return 0;
    _needed = _filesIn(plan);
    await AppStorage.flush();
    await Backups.snapshot(
      Backups.beforeSync,
      include: BackupContents.light(await _tracksGoing(plan)),
    );
    _newIds = await Library.shared.holdScoreIds(
      plan.ops
          .whereType<PutScore>()
          .where((o) => Library.shared.scoreByUid(o.score.uid) == null)
          .length,
    );
    return SectionStamper.quietly(() async {
      final lib = Library.shared;
      final puts = _ScorePuts(lib);
      var changed = 0;
      final renamed = <String, String>{};
      for (final ReUid(:from, :to) in plan.ops.whereType<ReUid>()) {
        lib.renameScoreUid(from, to);
        renamed[from] = to;
      }
      bool book(SyncOp op) => op is PutScore && !op.score.isItem;
      final books = plan.ops.where(book).cast<PutScore>();
      // A version holds its pieces too, and the buttons that open it: all of
      // them first, as they are.
      for (final op in books) {
        if (puts.byUid(op.score.uid) case final s?) {
          final parts = await _partsOf(puts, op, plan);
          await _keepVersion(s, parts[ScoreSection.document]);
        }
      }
      for (final op in [
        // Before their pieces, which show their pages.
        ...books,
        ...plan.ops.where((o) => !book(o)),
      ]) {
        // Scores put in a row go into the library together.
        if (op is! PutScore) puts.flush();
        switch (op) {
          case ReUid():
            break;
          case PutScore():
            if (await _putScore(puts, op, plan)) changed++;
          case TrashScore(:final uid, :final at):
            lib.trashSyncedScore(uid, at);
            changed++;
          case PutGroup(kind: GroupKind.library, :final group):
            lib.putSyncedLibrary(
              MusicLibrary(
                uid: group.uid,
                name: group.name,
                updatedAt: group.at,
                categories: categoriesFromJson(group.data['categories']),
                folders: SetlistFolders.fromJson(group.data[libraryFoldersKey]),
              ),
            );
            changed++;
          case PutGroup(kind: GroupKind.setlist, :final group):
            lib.putSyncedSetlist(
              setlistFromGroup(group, lib),
              recoveredAt: group.recovered,
            );
            changed++;
          case PutGroup(kind: GroupKind.paper, :final group):
            if (await _putPaper(group)) changed++;
          case DeleteGroup(kind: GroupKind.paper, :final uid, :final at):
            OwnPapers.shared.putGone(uid, at);
            changed++;
          case DeleteGroup(kind: GroupKind.library, :final uid, :final at):
            lib.deleteSyncedLibrary(uid, at);
            changed++;
          case DeleteGroup(kind: GroupKind.setlist, :final uid, :final at):
            lib.trashSyncedSetlist(uid, at);
            changed++;
        }
      }
      puts.flush();
      if (renamed.isNotEmpty) {
        renameSavedButtonScores((ref) => renamed[ref] ?? ref);
      }
      if (_midiChanged) MidiHub.shared.save();
      // Layers the ink just written is on, made on the other side.
      if (SharedLayers.adopt(plan.layers)) PrefsStore.save();
      ScoreMarks.clearCache();
      ScoreInk.clearCache();
      for (final id in _practice) {
        PracticeTools.openFor(id)?.reload();
      }
      lib.syncApplied();
      await fingerprints.save();
      // Every document written above lands in one transaction, on the
      // library's background connection.
      await AppStorage.flush();
      lib.releaseScoreIds();
      return changed;
    }).whenComplete(() async {
      _aside.clear();
      _parts.clear();
      _pagesTaken.clear();
      try {
        await _asideDir?.delete(recursive: true);
      } on FileSystemException {
        // A temporary folder: the system clears it.
      }
      _asideDir = null;
    });
  }
}

/// Scores sync puts in the library, kept here until [flush] so each put
/// doesn't copy the library. They're found by uid ([byUid]).
class _ScorePuts {
  _ScorePuts(this.lib);

  final Library lib;
  final _pending = <int, Score>{};
  Map<String, Score>? _byUid;

  Map<String, Score> get _index {
    if (_byUid case final m?) return m;
    // As [LibrarySync.scoreByUid]: the library's first, then the Trash's.
    final m = <String, Score>{};
    for (final t in lib.trash) {
      m.putIfAbsent(t.score.uid, () => t.score);
    }
    final live = <String, Score>{};
    for (final s in lib.scores) {
      live.putIfAbsent(s.uid, () => s);
    }
    return _byUid = m..addAll(live);
  }

  Score? byUid(String uid) => _index[uid];

  void put(Score s) {
    _pending[s.id] = s;
    _index[s.uid] = s;
  }

  /// Puts the scores waiting into the library.
  void flush() {
    if (_pending.isEmpty) return;
    lib.putSyncedScores([..._pending.values]);
    _pending.clear();
    _byUid = null;
  }
}

/// Setlist [g] (as sent) for [lib]: its scores turned into local ids;
/// scores this library doesn't have become empty slots that wait for them.
Setlist setlistFromGroup(SideGroup g, Library lib) {
  // One in the Trash keeps its place, as in any setlist.
  final ids = {
    for (final t in lib.trash) t.score.uid: t.score.id,
    ...lib.idsByUid,
  };
  final scoreIds = <int>[];
  final slots = <SetlistPlaceholder>[];
  final waiting = <int, String>{};
  for (final (i, e) in g.entries.indexed) {
    final uid = e['u'] as String?;
    final id = uid == null ? null : ids[uid];
    if (id != null) {
      scoreIds.add(id);
    } else {
      slots.add((index: i, note: (e['n'] ?? e['t']) as String? ?? ''));
      if (uid != null) waiting[i] = uid;
    }
  }
  return Setlist.fromJson({
    ...g.data,
    'id': 'synced',
    'uid': g.uid,
    'name': g.name,
    'updatedAt': g.at.toIso8601String(),
  }).copyWith(scoreIds: scoreIds, placeholders: slots, waiting: waiting);
}
