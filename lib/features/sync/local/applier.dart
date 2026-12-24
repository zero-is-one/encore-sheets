import 'dart:io';
import 'dart:math' as math;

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
import '../../../core/pdf/open_documents.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/backup.dart';
import '../../../core/storage/backup_parts.dart';
import '../../../core/storage/library_lock.dart';
import '../../../core/storage/replace_file.dart';
import '../../../core/values/value_match.dart' show sameValue;
import '../../import/paper/own_papers.dart';
import '../../import/paper/paper.dart';
import '../../midi/midi_hub.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/annotation/layers/annotation_layer.dart';
import '../../reader/annotation/layers/shared_layers.dart';
import '../../reader/marks/button_score.dart';
import '../../reader/marks/piece_pages.dart';
import '../../reader/marks/score_marks.dart';
import '../../reader/practice/practice_cues.dart';
import '../../reader/practice/practice_tools.dart';
import '../../reader/search/page_text_index.dart';
import '../../reader/settings/prefs_store.dart';
import '../../trash/earlier_version_actions.dart';
import '../engine/hold_pages.dart';
import '../engine/ink_merge.dart';
import '../model/canonical.dart' show contentKey;
import '../model/ink_parts.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';
import 'fingerprints.dart';
import 'local_side.dart';
import 'score_sections.dart';
import 'section_stamper.dart';
import 'stamp_sync.dart';

part 'applier_layers.dart';
part 'applier_meanwhile.dart';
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

  /// The scores that get changes, as they were before any, by uid.
  final _had = <String, Score>{};

  /// Their practice settings then.
  final _hadPractice = <String, Map<String, Object?>>{};

  /// When the scores to be deleted, and their books and pieces, were edited
  /// before any change ([_goingDates]), by uid.
  final _hadGoing = <String, Map<String, String>>{};

  /// The pieces of the books that get changes then, as [_goingDates] has
  /// them, by the book's uid.
  final _hadPieces = <String, Map<String, String>>{};

  /// When the pages of the scores that get changes, and of their books,
  /// were changed last then, by uid.
  final _hadPages = <String, DateTime?>{};

  /// Books that got other pages.
  final _replaced = <String>{};

  /// Scores whose pages the user changed since this began, or books with a
  /// piece they made or edited: they keep them.
  final _ownPages = <String>{};

  /// Scores whose track has the page turns of the pages before
  /// ([SidePlan.oldTurns]), by uid.
  final _oldTurns = <String>{};

  /// Which of those were in the Trash.
  final _hadTrashed = <String>{};

  /// The setlists, libraries and papers that get changes, as [_groupDate]
  /// had them before any.
  final _hadGroups = <(GroupKind, String), String?>{};

  /// When what's on the pages of a book, whose version was kept, was edited
  /// ([_pagesDate]), by uid.
  final _versions = <String, String>{};

  /// Whether the page turns of a score's track come with its pages.
  bool _carriesTurns = true;

  /// Scores whose practice settings or track were written.
  final _practice = <int>{};

  /// Scores that show other pages now, and pieces of them.
  final _repaged = <int>{};

  /// The files this plan puts somewhere (received or here), by hash, and those of them that were in
  /// the library but had to make way for another (see [_setAside]).
  Set<String> _needed = const {};
  final _aside = <String, File>{};
  Directory? _asideDir;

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
    _carriesTurns = plan.audio;
    _oldTurns.addAll(plan.oldTurns);
    await AppStorage.flush();
    await Backups.snapshot(
      Backups.beforeSync,
      include: BackupContents.light(await _tracksGoing(plan)),
    );
    // That may have taken a while.
    await check?.call(plan);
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
      _aside.clear();
      _parts.clear();
      _pagesTaken.clear();
      _had.clear();
      _hadPractice.clear();
      _hadGoing.clear();
      _hadPieces.clear();
      _hadPages.clear();
      _replaced.clear();
      _ownPages.clear();
      _oldTurns.clear();
      _hadTrashed.clear();
      _hadGroups.clear();
      _versions.clear();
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
    for (final op in plan.ops.whereType<PutScore>()) {
      if (puts.byUid(op.score.uid) case final s?) {
        _had[s.uid] = s;
        _hadPractice[s.uid] = {...?AppStorage.read('practice/${s.id}')};
        if (lib.isTrashed(s.id)) _hadTrashed.add(s.uid);
        _hadPieces[s.uid] = _editsOf(lib.itemsOf(s));
      }
      for (final uid in [op.score.uid, op.score.parent]) {
        if (puts.byUid(uid) case final s?) {
          _hadPages[uid] = s.edited[ScoreSection.document];
        }
      }
    }
    for (final op in plan.ops.whereType<TrashScore>()) {
      _hadGoing[op.uid] = _goingDates(op, plan);
    }
    for (final op in plan.ops) {
      if (_groupOf(op) case final g?) _hadGroups[g] = _groupDate(lib, g);
    }
    bool book(SyncOp op) => op is PutScore && !op.score.isItem;
    final books = plan.ops.where(book).cast<PutScore>();
    // A version holds its pieces too, and the buttons that open it: all of
    // them first, as they are.
    for (final op in books) {
      if (puts.byUid(op.score.uid) case final s?) {
        final parts = await _partsOf(puts, op, plan);
        await _keepVersion(s, parts[ScoreSection.document]);
        _versions[s.uid] = _pagesDate(s);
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
      // What the user changed since this began is the later, and goes by the
      // next sync.
      if (_groupOf(op) case final g? when _groupDate(lib, g) != _hadGroups[g]) {
        continue;
      }
      switch (op) {
        case ReUid():
          break;
        case PutScore():
          if (await _putScore(puts, op, plan)) done.add(op);
          if (_reopen != null) {
            // What's open shows its new pages with what's on them.
            puts.flush();
            _refresh();
          }
        case TrashScore(:final uid, :final at):
          final book = lib.scoreByUid(uid)?.parent;
          // Kept with the pages it's on; gone with them, whatever it is now.
          if (_ownPages.contains(book)) continue;
          if (!_replaced.contains(book) && await _editedSince(op, plan)) {
            continue;
          }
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
      if (await _putTrack(puts, op, plan)) done.add(op);
    }
    changed += done.length;
    puts.flush();
    if (renamed.isNotEmpty) {
      SectionStamper.quietlySync(
        () => renameSavedButtonScores((ref) => renamed[ref] ?? ref),
      );
    }
    if (_midiChanged) {
      await _saveEdits(const ['midi']);
      SectionStamper.writeSynced('midi', MidiHub.shared.toJson());
    }
    // Layers the ink just written is on, made on the other side.
    if (SharedLayers.adopt(plan.layers)) PrefsStore.save();
    _refresh();
    await fingerprints.save();
    // Every document written above lands in one transaction, on the
    // library's background connection.
    await AppStorage.flush();
    lib.releaseScoreIds();
    return changed;
  }

  /// The setlist, library or paper [op] changes.
  static (GroupKind, String)? _groupOf(SyncOp op) => switch (op) {
    PutGroup(:final kind, :final group) => (kind, group.uid),
    DeleteGroup(:final kind, :final uid) => (kind, uid),
    _ => null,
  };

  /// When [g] was edited here; null when it isn't here.
  static String? _groupDate(Library lib, (GroupKind, String) g) {
    final (kind, uid) = g;
    switch (kind) {
      case GroupKind.setlist:
        final l = lib.setlistByUid(uid);
        return l == null ? null : '${l.updatedAt}';
      case GroupKind.library:
        final l = lib.libraries.where((l) => l.uid == uid).firstOrNull;
        return l == null ? null : '${l.updatedAt} ${l.folders.updatedAt}';
      case GroupKind.paper:
        final p = OwnPapers.shared.byUid(uid);
        return p == null ? null : '${p.updatedAt}';
    }
  }

  /// Has what's open show what was written.
  void _refresh() {
    ScoreMarks.clearCache();
    ScoreInk.clearCache();
    for (final id in _practice) {
      SectionStamper.quietlySync(() => PracticeTools.openFor(id)?.reload());
    }
    for (final id in _repaged) {
      final old = _oldTurns.contains(Library.shared.tryById(id)?.uid);
      SectionStamper.quietlySync(
        () => PracticeCues.keepSynced(id, track: _carriesTurns && !old),
      );
    }
    _repaged.clear();
    SectionStamper.quietlySync(Library.shared.syncApplied);
    final reopen = _reopen;
    _reopen = null;
    if (reopen == null) return;
    PageTextIndex.performing(this, false);
    reopen();
  }

  /// Saves the user's own edits of [docs] made while this runs, with their
  /// dates, before these documents are written.
  Future<void> _saveEdits(List<String> docs) async {
    if (docs.any(SectionStamper.waiting)) await AppStorage.flush();
    // Also of what was saved a moment ago.
    SectionStamper.dateNow();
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
