import 'dart:io';

import '../../../core/library/library.dart';
import '../../../core/midi/midi_message.dart';
import '../../../core/models/music_library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/score_category.dart';
import '../../../core/models/score_section.dart';
import '../../../core/models/setlist.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/backup.dart';
import '../../midi/midi_hub.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/marks/score_marks.dart';
import '../../reader/score_display.dart';
import '../../reader/settings/prefs_store.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';
import 'fingerprints.dart';
import 'score_sections.dart';
import 'section_stamper.dart';
import 'stamp_sync.dart';

part 'applier_parts.dart';

/// A file sync can put in the library: received (staged) or already here.
typedef FileSource = File? Function(String hash);

/// Makes a [SidePlan]'s changes in this device's library: scores and their
/// parts, the Trash, setlists and libraries. A snapshot is kept first;
/// every change keeps the time it was made on the other side.
class LocalApplier {
  LocalApplier({required this.files, required this.fingerprints, this.onEvent});

  /// Where the files the changes need come from.
  final FileSource files;
  final Fingerprints fingerprints;
  final void Function(SyncEvent e)? onEvent;

  final StampMapper _stamps = StampMapper();
  bool _prefsChanged = false;
  bool _midiChanged = false;

  /// Applies [plan]. Returns how many scores, setlists and libraries
  /// changed.
  Future<int> apply(SidePlan plan) async {
    if (plan.isEmpty) return 0;
    await AppStorage.flush();
    await Backups.snapshot('Before sync');
    return SectionStamper.quietly(() async {
      final lib = Library.shared;
      var changed = 0;
      for (final op in plan.ops) {
        switch (op) {
          case ReUid(:final from, :final to):
            lib.renameScoreUid(from, to);
          case PutScore():
            if (await _putScore(lib, op, plan)) changed++;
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
              ),
            );
            changed++;
          case PutGroup(kind: GroupKind.setlist, :final group):
            lib.putSyncedSetlist(setlistFromGroup(group, lib));
            changed++;
          case DeleteGroup(kind: GroupKind.library, :final uid, :final at):
            lib.deleteSyncedLibrary(uid, at);
            changed++;
          case DeleteGroup(kind: GroupKind.setlist, :final uid, :final at):
            lib.deleteSyncedSetlist(uid, at);
            changed++;
        }
      }
      if (_prefsChanged) PrefsStore.save();
      if (_midiChanged) MidiHub.shared.save();
      ScoreMarks.clearCache();
      ScoreInk.clearCache();
      lib.syncApplied();
      fingerprints.save();
      await AppStorage.flush();
      return changed;
    });
  }
}

/// Setlist [g] (as sent) for [lib]: its scores turned into local ids;
/// scores this library doesn't have become empty slots that wait for them.
Setlist setlistFromGroup(SideGroup g, Library lib) {
  final ids = lib.idsByUid;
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
