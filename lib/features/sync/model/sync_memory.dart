import '../../../core/models/score_section.dart';
import '../engine/planner_options.dart' show AudioMode;
import 'canonical.dart';
import 'details_view.dart';
import 'pieces.dart';
import 'snapshot.dart';
import 'sync_plan.dart';

/// What both sides had when they last synced, as fingerprints: for each
/// score its parts by name ([partName], annotations page by page), and for
/// each setlist, library and paper one. The next sync with the same peer
/// tells from it which side changed since, whatever their clocks say.
///
/// Also used for one side's fingerprints as they are now ([fingerprintsOf]).
class SyncMemory {
  SyncMemory({
    Map<String, Map<String, String?>>? scores,
    Map<String, String>? groups,
  }) : scores = scores ?? {},
       groups = groups ?? {};

  factory SyncMemory.fromJson(Map<String, Object?> j) => SyncMemory(
    scores: {
      for (final e in ((j['scores'] as Map?) ?? const {}).entries)
        e.key as String: (e.value as Map).cast<String, String?>(),
    },
    groups: ((j['groups'] as Map?) ?? const {}).cast<String, String>(),
  );

  /// Score uid → part → fingerprint ('' : empty), and those of the pieces of
  /// a part ([Pieces]). With [ink] there, the
  /// annotations are known: each page and the score's layers have a part of
  /// their own ([inkPart]), one that's missing is empty, and a null one
  /// isn't known. The kinds of marks are kept as [markParts] ([partsOf]),
  /// and the pieces of the linked track as [trackParts].
  final Map<String, Map<String, String?>> scores;

  /// [groupPart] → fingerprint, and those of its pieces ([Pieces]); a
  /// library's setlist folders have their own ([foldersPart], [partsOf]).
  final Map<String, String> groups;

  static const ink = 'ink';
  static const markParts = 'marks';

  /// The linked track without its file, as compared when files aren't sent.
  static const audioSettings = 'audioSettings';

  /// The pieces of the linked track ([trackPieces]) are kept as these: of
  /// [ScoreSection.audio], and of [audioSettings].
  static const trackParts = {'audio': 'track', audioSettings: 'trackSettings'};

  static String inkPart(String key) => '$ink/$key';

  static String groupPart(GroupKind kind, String uid) => '${kind.name}/$uid';

  static const _folders = 'folders/';

  /// What the setlist folders of library [uid] are remembered as.
  static String foldersPart(String uid) => '$_folders$uid';

  static bool isFolders(String part) => part.startsWith(_folders);

  /// The [groupPart] that group [part] comes with: its own, but for
  /// [foldersPart].
  static String groupOf(String part) => isFolders(part)
      ? groupPart(GroupKind.library, part.substring(_folders.length))
      : part;

  /// What [section] is remembered as ([ink] has parts of its own).
  static String partName(ScoreSection section, AudioMode audio) =>
      section == ScoreSection.audio && audio == AudioMode.noTransfer
      ? audioSettings
      : section.name;

  /// The fingerprint part [name] of score [uid] had; null when it isn't
  /// known.
  String? part(String uid, String name) => scores[uid]?[name];

  /// The fingerprint page (or layers) [key] of score [uid]'s annotations
  /// had ('' : empty); null when it isn't known.
  String? inkWas(String uid, String key) {
    final s = scores[uid];
    if (s == null || !s.containsKey(ink)) return null;
    final name = inkPart(key);
    return s.containsKey(name) ? s[name] : '';
  }

  bool knowsInk(String uid) => scores[uid]?.containsKey(ink) ?? false;

  Map<String, Object?> toJson() => {'scores': scores, 'groups': groups};

  bool sameAs(SyncMemory other) =>
      contentKey(toJson()) == contentKey(other.toJson());
}

/// The linked track [v] without its file: what's compared when files
/// aren't sent (each device keeps its own).
SectionValue audioWithoutFile(SectionValue v) => v.data is! Map
    ? v
    : SectionValue(
        at: v.at,
        data: {...(v.data! as Map).cast<String, Object?>()}..remove('file'),
      );

/// The pieces of linked track [data]: the page turns learned while it
/// played, and the rest.
Pieces trackPieces(Object? data) => {
  if (data is Map) ...{
    'rest': pieceKey({...data}..remove('cues')),
    if (data case {'cues': final List<Object?> cues} when cues.isNotEmpty)
      'cues': pieceKey(cues),
  },
};

/// The fingerprint of group [g] as sync compares it: a library's setlist
/// folders are settled apart, so they don't count.
String groupKeyOf(GroupKind kind, SideGroup g) => shortKey(
  kind == GroupKind.library
      ? contentKey({...g.data}..remove(libraryFoldersKey))
      : g.key,
);

/// The pieces of part [section] of a score that are settled apart.
Pieces sectionPiecesOf(ScoreSection section, SectionValue v) =>
    switch (section) {
      ScoreSection.details => detailsPieces(v.data),
      ScoreSection.groups => scoreLibraryPieces(v.data),
      _ => const {},
    };

/// The pieces of group [g] that are settled apart.
Pieces groupPiecesOf(GroupKind kind, SideGroup g) => switch (kind) {
  GroupKind.library => libraryPieces(g),
  GroupKind.setlist => setlistPieces(g),
  GroupKind.paper => const {},
};

/// The fingerprints of everything in [s]. Annotations that are the same in
/// [like] take their pages' fingerprints from there.
SyncMemory fingerprintsOf(Snapshot s, {Snapshot? like}) => SyncMemory(
  scores: {
    for (final e in s.scores.entries)
      e.key: _partsOf(e.value, like?.scores[e.key]),
  },
  groups: {
    for (final (kind, groups) in [
      (GroupKind.setlist, s.setlists),
      (GroupKind.library, s.libraries),
      (GroupKind.paper, s.papers),
    ])
      for (final g in groups.values) ...{
        SyncMemory.groupPart(kind, g.uid): groupKeyOf(kind, g),
        for (final e in groupPiecesOf(kind, g).entries)
          '${SyncMemory.groupPart(kind, g.uid)}/${e.key}': e.value,
        if (kind == GroupKind.library)
          ..._foldersOf(g.uid, g.data[libraryFoldersKey]),
      },
  },
);

Map<String, String> _foldersOf(String uid, Object? folders) {
  final name = SyncMemory.foldersPart(uid);
  final whole = foldersKeyOf(folders);
  return {name: whole, ...partsOf(name, whole, folderPieces(folders))};
}

Map<String, String?> _partsOf(SideScore s, SideScore? like) {
  final out = <String, String?>{};
  for (final MapEntry(key: section, value: v) in s.sections.entries) {
    switch (section) {
      // Only a date.
      case ScoreSection.display:
        break;
      case ScoreSection.annotations:
        final twin = like?.sections[section];
        final keys = twin != null && twin.key == v.key
            ? twin.inkKeys
            : v.inkKeys;
        out[SyncMemory.ink] = '';
        for (final e in keys.entries) {
          out[SyncMemory.inkPart(e.key)] = e.value;
        }
      case ScoreSection.audio:
        for (final (name, v) in [
          (section.name, v),
          (SyncMemory.audioSettings, audioWithoutFile(v)),
        ]) {
          out[name] = v.shortKey;
          out.addAll(
            partsOf(
              SyncMemory.trackParts[name]!,
              v.shortKey,
              trackPieces(v.data),
            ),
          );
        }
      default:
        out[section.name] = v.shortKey;
        for (final e in sectionPiecesOf(section, v).entries) {
          out['${section.name}/${e.key}'] = e.value;
        }
        if (section == ScoreSection.details) {
          final marks = out['${section.name}/marks'] ?? '';
          out.addAll(partsOf(SyncMemory.markParts, marks, markPieces(v.data)));
        }
    }
  }
  return out;
}
