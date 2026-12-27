import 'dart:convert';
import 'dart:io';

import '../../core/library/earlier_versions.dart';
import '../../core/library/library.dart';
import '../../core/library/library_import.dart';
import '../../core/library/page_ids.dart';
import '../../core/library/pdf_sources.dart';
import '../../core/models/score.dart';
import '../../core/storage/app_storage.dart';
import '../../core/storage/save_trouble.dart';
import '../pages/page_editor_actions.dart' show PagesChanged;
import '../reader/annotation/annotation_session.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/layers/score_layers.dart';
import '../reader/marks/bookmark_items.dart';
import '../reader/marks/score_marks.dart';
import '../reader/marks/score_marks_json.dart';
import '../reader/marks/score_openers.dart';
import '../reader/practice/practice_cues.dart';
import '../share/score_package.dart';

/// Where a version's marks keep the page turns the score's audio learnt.
const _audioCues = 'audioCues';

/// The file of the synced track whose turns are in [_audioCues] as `track`:
/// one not in the audio library then.
const _trackFile = 'audioTrack';

/// Where they keep the pieces made from its bookmarks: by uid, the ink,
/// marks and page turns that are a piece's own.
const _pieces = 'pieces';

/// Where they keep which pages each of those pieces shows: its first and
/// its last, by uid.
const _ranges = 'pieceRanges';

/// Where they keep the ids of its pages ([PageIds]).
const _pageIds = 'pageIds';

/// Where they keep the buttons in other scores that open this one or its
/// pieces ([openersOf]).
const _openers = 'openers';

/// Keeps [score] in the Trash as it is now, before its PDF is rewritten:
/// the PDF with its ink and marks, and its pieces'. See [EarlierVersions.keep] for [pending].
Future<EarlierVersion> keepEarlierVersion(
  Score score, {
  bool pending = false,
}) async {
  final path = Library.pathOf(score);
  final ids = await PageIds.now(score);
  // Page edits move those in the Trash too.
  final pieces = [
    ...Library.shared.itemsOf(score),
    ...Library.shared.trashedItemsOf(score),
  ];
  return EarlierVersions.shared.keep(
    score,
    file: path == null ? null : File(path),
    pdf: path == null ? await scorePdfBytes(score) : null,
    ink: ScoreInk.of(score.id).toPackage(),
    marks: {
      ...marksToJson(ScoreMarks.of(score.id)),
      ..._cuesOf(score.id),
      _pageIds: ?ids,
      _pieces: {for (final i in pieces) i.uid: _pieceContent(i)},
      _ranges: {
        for (final i in pieces) i.uid: [i.from, i.to],
      },
      _openers: openersOf({score.uid, for (final i in pieces) i.uid}),
    },
    pending: pending,
  );
}

Map<String, Object?> _pieceContent(Score piece) => {
  'ink': ScoreInk.of(piece.id).toPackage(),
  'marks': marksToJson(ScoreMarks.of(piece.id)),
  ..._cuesOf(piece.id),
};

Map<String, Object?> _cuesOf(int id) {
  final cues = PracticeCues.toJson(id);
  return {
    _audioCues: cues,
    if (cues.containsKey('track')) _trackFile: PracticeCues.trackFile(id),
  };
}

/// The pages of [score] are about to change: ends the notes being typed on
/// it and its pieces, and lets go of the ink chosen there, which is known by
/// its place on its page.
void letGoOfInk(Score score) {
  final ids = {
    score.id,
    for (final i in Library.shared.itemsOf(score)) i.id,
    for (final i in Library.shared.trashedItemsOf(score)) i.id,
  };
  AnnotationSession.finishTyping(ids);
  ids.forEach(AnnotationSession.inkEditedElsewhere);
}

/// The score [v] is a version of, if it's in the library (not the Trash).
Score? scoreOfVersion(EarlierVersion v) {
  final s = Library.shared.scoreByUid(v.uid);
  return s == null ? null : Library.shared.liveScore(s.id);
}

/// Puts [v] back in its score. What it replaces goes to the Trash the same
/// way, so this can be reversed. False when the score isn't in the library.
Future<bool> restoreEarlierVersion(EarlierVersion v) async {
  final library = Library.shared;
  final score = scoreOfVersion(v);
  if (score == null) return false;
  final revision = Library.revisionOf(score.id);
  final content = await EarlierVersions.shared.read(v);
  // Kept with what's replaced.
  letGoOfInk(score);
  // The limits wait until [v] is back: it may be the one over them.
  // A PDF that's gone missing can't be kept, but can be put back.
  const settle = Duration(minutes: 1);
  final replaced = Library.isMissing(score)
      ? null
      : await keepEarlierVersion(score, pending: true);
  var checked = false;
  try {
    await _putBack(
      library,
      score,
      content,
      v,
      revision,
      onChecked: () => checked = true,
    );
  } on Object {
    // Nothing was replaced: a copy of what's there needn't push [v] out.
    if (replaced != null) {
      !checked || Library.revisionOf(score.id) == revision
          ? EarlierVersions.shared.remove(replaced)
          : EarlierVersions.shared.written(replaced, settle: settle);
    }
    rethrow;
  }
  if (replaced != null) {
    EarlierVersions.shared.written(replaced, settle: settle);
  }
  if (await _removeSaved(v)) EarlierVersions.shared.trim();
  return true;
}

/// Undoes the page edit that [v] was kept for, leaving nothing in the
/// Trash. False when the score isn't in the library.
Future<bool> undoToEarlierVersion(EarlierVersion v) async {
  final library = Library.shared;
  final score = scoreOfVersion(v);
  if (score == null) return false;
  final revision = Library.revisionOf(score.id);
  final content = await EarlierVersions.shared.read(v);
  await _putBack(library, score, content, v, revision);
  await _removeSaved(v);
  return true;
}

/// Erases [v], whose ink and marks were just put back, once they're saved
/// there. It stays, and this is false, when they can't be (a full disk).
Future<bool> _removeSaved(EarlierVersion v) async {
  await AppStorage.flush();
  if (SaveTrouble.shared.unsaved) return false;
  EarlierVersions.shared.remove(v);
  return true;
}

/// Throws [PagesChanged] when a sync brought another PDF since [revision],
/// and a [StateError] when the score went to the Trash meanwhile;
/// else [onChecked] is called, right before the PDF is replaced.
Future<void> _putBack(
  Library library,
  Score score,
  EarlierContent content,
  EarlierVersion version,
  int revision, {
  void Function()? onChecked,
}) async {
  final changedAt = version.changedAt;
  final typing = _typingOn(score, await PageIds.now(score));
  await library.replacePdf(
    score,
    content.pdf,
    pageIds: (content.marks[_pageIds] as List?)?.cast(),
    check: () {
      if (Library.revisionOf(score.id) != revision) throw const PagesChanged();
      if (library.liveScore(score.id) == null) {
        throw StateError('The score is gone');
      }
      onChecked?.call();
    },
  );
  PdfSources.shared.replaced(score.uid, version.source);
  letGoOfInk(score);
  ScoreInk.of(score.id).restorePackage(content.ink);
  final marks = marksFromJson(score.id, content.marks);
  final ownOpeners = openersIn(score.uid, marks);
  if (content.marks[_audioCues] case final Map<Object?, Object?> cues) {
    PracticeCues.restore(
      score.id,
      cues.cast(),
      trackFile: content.marks[_trackFile] as String?,
    );
  }
  // Pieces that went to the Trash with their bookmarks come back as they
  // were, rather than being made again; ones already erased are made
  // again. Those deleted before this version was kept stay deleted.
  final trashedAt = {for (final t in library.trash) t.score.uid: t.deletedAt};
  final uids = [for (final b in marks.bookmarks) b.ownItem ? b.item : ''];
  for (final b in marks.bookmarks) {
    if (!b.ownItem || b.item.isEmpty) continue;
    final item = library.scoreByUid(b.item);
    if (item == null) {
      final erased = library.erasedScores[b.item];
      if (erased == null || !erased.isBefore(changedAt)) b.item = '';
    } else if (trashedAt[b.item] case final at? when !at.isBefore(changedAt)) {
      library.recover(item.id);
    }
  }
  final put = ScoreMarks.of(score.id)
    ..copyFrom(marks)
    ..changed();
  // Then what's on each piece, now that it shows its pages of before.
  final pieces = (content.marks[_pieces] as Map?) ?? const {};
  for (final (i, uid) in uids.indexed) {
    final piece = liveItemOf(put.bookmarks[i]);
    if (piece == null) continue;
    if (pieces[uid] case final Map<Object?, Object?> was) {
      _putBackPiece(piece, was.cast());
    }
  }
  _putBackTrashed(score, pieces, (content.marks[_ranges] as Map?) ?? const {});
  // Last: the pages moving back moved these along.
  restoreOpeners([...?(content.marks[_openers] as List?), ...ownOpeners]);
  _moveTyping(score, typing, (content.marks[_pageIds] as List?)?.cast());
}

/// [score] with its pieces, also those in the Trash.
List<Score> _withPieces(Score score) => [
  Library.shared.byId(score.id),
  ...Library.shared.itemsOf(score),
  ...Library.shared.trashedItemsOf(score),
];

/// The practice notes still being typed on a page of [score] or its pieces:
/// the id of that page ([ids]) by score.
Map<int, String?> _typingOn(Score score, List<String>? ids) => {
  for (final s in _withPieces(score))
    if (ScoreMarks.of(s.id) case ScoreMarks(:final noteDraft, :final draftPage?)
        when noteDraft.isNotEmpty)
      s.id: ids?.elementAtOrNull(s.from + draftPage),
};

/// Those notes ([typing]) stay on their pages, which are now where [ids]
/// has them. On a page that's gone, one is about the whole score.
void _moveTyping(Score score, Map<int, String?> typing, List<String>? ids) {
  for (final s in _withPieces(score)) {
    if (!typing.containsKey(s.id)) continue;
    final id = typing[s.id];
    final page = id == null || ids == null ? -1 : ids.indexOf(id) - s.from;
    ScoreMarks.of(s.id).draftPage = page >= 0 && page < s.pages ? page : null;
  }
}

/// The pieces of [score] that are in the Trash stay there, but show their
/// pages of before ([ranges]) with what was on them ([pieces]).
void _putBackTrashed(
  Score score,
  Map<Object?, Object?> pieces,
  Map<Object?, Object?> ranges,
) {
  final changed = <Score>[];
  for (final piece in Library.shared.trashedItemsOf(score)) {
    final was = pieces[piece.uid];
    final range = ranges[piece.uid];
    if (was is! Map || range is! List) continue;
    final [from as int, to as int] = range;
    if (_putBackPiece(piece, was.cast()) ||
        (from, to) != (piece.from, piece.to)) {
      changed.add(
        piece.copyWith(
          from: from,
          to: to,
          pages: to - from + 1,
          annotated: !ScoreInk.of(piece.id).isEmpty,
        ),
      );
    }
  }
  Library.shared.updateTrashedItems(changed);
}

/// False when [piece] still was as it [was].
bool _putBackPiece(Score piece, Map<String, Object?> was) {
  // A book may have hundreds: only those that changed are saved.
  if (jsonEncode(_pieceContent(piece)) == jsonEncode(was)) {
    // Its pages may be others all the same.
    ScoreMarks.of(piece.id).forgetZoneSearch();
    ScoreInk.of(piece.id).aspectOf = null;
    return false;
  }
  ScoreInk.of(piece.id).restorePackage((was['ink']! as Map).cast());
  PracticeCues.restore(
    piece.id,
    (was[_audioCues]! as Map).cast(),
    trackFile: was[_trackFile] as String?,
  );
  ScoreMarks.of(piece.id)
    ..copyFrom(marksFromJson(piece.id, (was['marks']! as Map).cast()))
    ..changed();
  return true;
}

/// Makes a new score called [title] from [v], which stays in the Trash.
/// Its score, if there is one, is left alone.
Future<Score> earlierVersionAsScore(
  EarlierVersion v, {
  required String title,
}) async {
  final library = Library.shared;
  final content = await EarlierVersions.shared.read(v);
  final from = library.scoreByUid(v.uid);
  final made = await library.importPdf(
    content.pdf,
    fileName: '$title.pdf',
    title: title,
    composer: v.composer,
    tags: from?.tags ?? const [],
    // One in the Trash still has the libraries deleted since.
    libraries: [
      for (final uid in from?.libraries ?? const <String>[])
        if (library.libraryByUid(uid) != null) uid,
    ],
    source: v.source,
  );
  if (from != null) {
    library.update(
      made.copyWith(
        era: from.era,
        categories: from.categories,
        rating: from.rating,
        difficulty: from.difficulty,
        keySignature: from.keySignature,
        seconds: from.seconds,
      ),
    );
  }
  ScoreInk.of(made.id).readPackage(content.ink);
  final marks = marksFromJson(made.id, content.marks);
  // The pieces made from its bookmarks stay the first score's.
  for (final b in marks.bookmarks) {
    b
      ..ownItem = false
      ..item = '';
  }
  ScoreMarks.of(made.id)
    ..copyFrom(marks)
    ..changed();
  return library.byId(made.id);
}
