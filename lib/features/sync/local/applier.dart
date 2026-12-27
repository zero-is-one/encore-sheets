import 'dart:io';

import '../../../core/library/earlier_versions.dart';
import '../../../core/library/library.dart';
import '../../../core/library/page_ids.dart';
import '../../../core/library/pdf_sources.dart';
import '../../../core/midi/midi_message.dart';
import '../../../core/models/music_library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/score_category.dart';
import '../../../core/models/score_section.dart';
import '../../../core/models/setlist.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/pdf/open_documents.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/edit_hold.dart';
import '../../../core/storage/library_lock.dart';
import '../../../core/storage/replace_file.dart';
import '../../../core/values/value_match.dart' show sameValue;
import '../../import/paper/own_papers.dart';
import '../../import/paper/paper.dart';
import '../../midi/midi_hub.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/annotation/layers/annotation_layer.dart';
import '../../reader/annotation/layers/shared_layers.dart';
import '../../reader/marks/bookmark_items.dart' show moveTrashedPieces;
import '../../reader/marks/button_score.dart';
import '../../reader/marks/score_marks.dart';
import '../../reader/practice/practice_cues.dart';
import '../../reader/practice/practice_tools.dart';
import '../../reader/search/page_text_index.dart';
import '../../reader/settings/prefs_store.dart';
import '../../trash/earlier_version_actions.dart';
import '../engine/items/page_layout.dart' show missingFile;
import '../engine/items/score_items.dart' show ownMarks;
import '../model/canonical.dart' show contentKey;
import '../model/details_view.dart' show startTuner;
import '../model/ink_parts.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';
import '../run/staging.dart';
import '../run/sync_peer.dart' show SyncConflict;
import 'fingerprints.dart';
import 'local_side.dart';
import 'score_sections.dart';
import 'section_stamper.dart';
import 'stamp_sync.dart';

part 'applier_layers.dart';
part 'applier_parts.dart';
part 'applier_puts.dart';
part 'applier_tracks.dart';
part 'applier_trashed.dart';

/// A file sync can put in the library: received (staged) or already here.
typedef FileSource = File? Function(String hash);

/// Makes a [SidePlan]'s changes in this device's library: scores and their
/// parts, the Trash, setlists, libraries and blank papers. A snapshot is kept first;
/// every change keeps the time it was made on the other side.
class LocalApplier {
  LocalApplier({
    required this.files,
    required this.fingerprints,
    this.onEvent,
    this.snapshot,
  });

  /// Where the files the changes need come from.
  final FileSource files;
  final Fingerprints fingerprints;
  final void Function(SyncEvent e)? onEvent;

  /// The backup file the changes are from, which may be one of this
  /// device's snapshots.
  final File? snapshot;

  final StampMapper _stamps = StampMapper();
  bool _midiChanged = false;

  /// Ids for the new scores ([LibrarySync.holdScoreIds]).
  List<int> _newIds = const [];

  /// How the pages of scores were changed ([PutScore.order]), by id, since
  /// the last [_refresh].
  final _moved = <int, List<int?>>{};

  /// Scores whose practice settings or track were written.
  final _practice = <int>{};

  /// How often this plan puts each file somewhere (received or here), by
  /// hash, and those of them that were in the library but had to make way
  /// for another (see [_setAside]).
  Map<String, int> _needed = const {};
  final _aside = <String, File>{};
  Directory? _asideDir;

  /// The versions kept of scores whose new PDF isn't there yet, by id.
  final _kept = <int, EarlierVersion>{};

  /// Opens the PDFs that were closed to replace one again ([_deleteOpen]).
  void Function()? _reopen;

  /// Applies [plan]. Returns how many scores, setlists, libraries and
  /// papers changed. [check] throws when the library isn't as it was
  /// planned for ([LocalSide.check]).
  Future<int> apply(
    SidePlan plan, {
    Future<void> Function(SidePlan plan)? check,
  }) async => plan.isEmpty
      ? 0
      // Not while a restore puts another library in place.
      : LibraryLock.run(() async {
          await check?.call(plan);
          return _start(plan, check);
        });

  Future<int> _start(
    SidePlan plan,
    Future<void> Function(SidePlan plan)? check,
  ) async {
    _needed = _filesIn(plan);
    await AppStorage.flush();
    await Backups.snapshot(
      Backups.beforeSync,
      include: BackupContents.light(await _tracksGoing(plan)),
      inUse: snapshot,
    );
    // That may have taken a while. The files are here: what's left takes a
    // moment, and nothing is edited meanwhile.
    return EditHold.run(() async {
      await AppStorage.flush();
      await check?.call(plan);
      return _write(plan);
    });
  }

  Future<int> _write(SidePlan plan) async {
    _newIds = await Library.shared.holdScoreIds(
      plan.ops
          .whereType<PutScore>()
          .where((o) => Library.shared.scoreByUid(o.score.uid) == null)
          .length,
    );
    final puts = _ScorePuts(Library.shared);
    try {
      return await _apply(plan, puts);
    } on Object {
      // What was done stays: scores here go with the files they got.
      puts.flush(added: false);
      _refresh();
      rethrow;
    } finally {
      // It stopped before their PDFs came.
      for (final v in _kept.values) {
        await EarlierVersions.shared.settlePending(v);
      }
      _kept.clear();
      _aside.clear();
      try {
        await _asideDir?.delete(recursive: true);
      } on FileSystemException {
        // A temporary folder: the system clears it.
      }
      _asideDir = null;
    }
  }

  Future<int> _apply(SidePlan plan, _ScorePuts puts) async {
    final lib = puts.lib;
    var changed = 0;
    final renamed = <String, String>{};
    for (final ReUid(:from, :to) in plan.ops.whereType<ReUid>()) {
      lib.renameScoreUid(from, to);
      renamed[from] = to;
    }
    // The other side has these already, so if this stops partway, the next
    // sync doesn't bring them.
    if (SharedLayers.adopt(plan.layers)) PrefsStore.save();
    void renameButtons() => SectionStamper.quietlySync(
      () => renameSavedButtonScores((ref) => renamed[ref] ?? ref),
    );
    if (renamed.isNotEmpty) renameButtons();
    bool book(SyncOp op) => op is PutScore && !op.score.isItem;
    final books = plan.ops.where(book).cast<PutScore>();
    // A version holds its pieces too, and the buttons that open it: all of
    // them first, as they are.
    for (final op in books) {
      if (puts.byUid(op.score.uid) case final s?) {
        await _keepVersion(s, op.score.sections[ScoreSection.document]);
      }
    }
    final done = <PutScore>{};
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
          if (await _putScore(puts, op, plan) && !op.onlyRelaid) done.add(op);
          if (_reopen != null) {
            // What's open shows its new pages with what's on them.
            puts.flush();
            _refresh();
          }
        case TrashScore(:final uid, :final at):
          lib.trashSyncedScore(uid, at);
          changed++;
        case PutGroup(kind: GroupKind.library, :final group):
          _renameInTrash(lib, group);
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
    // Last: a file of theirs may fail to come, and all else is in then.
    for (final op in plan.ops.whereType<PutScore>()) {
      if (await _putTrack(puts, op) && !op.onlyRelaid) done.add(op);
    }
    changed += done.length;
    puts.flush();
    // Those that came just now too.
    if (renamed.isNotEmpty) renameButtons();
    if (_midiChanged) {
      SectionStamper.writeSynced('midi', MidiHub.shared.toJson());
    }
    _refresh();
    await fingerprints.save();
    // Every document written above lands in one transaction, on the
    // library's background connection.
    await AppStorage.flush();
    lib.releaseScoreIds();
    return changed;
  }

  /// Has what's open show what was written.
  void _refresh() {
    ScoreMarks.clearCache(moved: {..._moved});
    _moved.clear();
    ScoreInk.clearCache();
    for (final id in _practice) {
      SectionStamper.quietlySync(() => PracticeTools.openFor(id)?.reload());
    }
    SectionStamper.quietlySync(Library.shared.syncApplied);
    final reopen = _reopen;
    _reopen = null;
    if (reopen == null) return;
    PageTextIndex.performing(this, false);
    reopen();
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
