import 'dart:io';

import '../../core/library/earlier_versions.dart';
import '../../core/library/library.dart';
import '../../core/library/library_import.dart';
import '../../core/library/pdf_sources.dart';
import '../../core/models/score.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/layers/score_layers.dart';
import '../reader/marks/score_marks.dart';
import '../reader/marks/score_marks_json.dart';
import '../reader/practice/practice_cues.dart';
import '../share/score_package.dart';

/// Where a version's marks keep the page turns the score's audio learnt.
const _audioCues = 'audioCues';

/// Keeps [score] in the Trash as it is now, before its PDF is rewritten:
/// the PDF with its ink and marks. See [EarlierVersions.keep] for [settle].
Future<EarlierVersion> keepEarlierVersion(
  Score score, {
  Duration settle = Duration.zero,
}) async {
  final path = Library.pathOf(score);
  return EarlierVersions.shared.keep(
    score,
    file: path == null ? null : File(path),
    pdf: path == null ? await scorePdfBytes(score) : null,
    ink: ScoreInk.of(score.id).toPackage(),
    marks: {
      ...marksToJson(ScoreMarks.of(score.id)),
      _audioCues: PracticeCues.toJson(score.id),
    },
    settle: settle,
  );
}

/// The score [v] is a version of, if it's in the library (not the Trash).
Score? scoreOfVersion(EarlierVersion v) {
  final s = Library.shared.scoreByUid(v.uid);
  return s == null ? null : Library.shared.liveScore(s.id);
}

/// Puts [v] back in its score. What it replaces goes to the Trash the same
/// way, so this can be reversed. False when the score isn't in the library.
Future<bool> restoreEarlierVersion(EarlierVersion v) async {
  final score = scoreOfVersion(v);
  if (score == null) return false;
  final content = await EarlierVersions.shared.read(v);
  // A PDF that's gone missing can't be kept, but can be put back.
  if (!Library.isMissing(score)) await keepEarlierVersion(score);
  await _putBack(score, content, v);
  EarlierVersions.shared.remove(v);
  return true;
}

/// Undoes the page edit that [v] was kept for, leaving nothing in the
/// Trash.
Future<void> undoToEarlierVersion(EarlierVersion v) async {
  final score = scoreOfVersion(v);
  if (score == null) return;
  await _putBack(score, await EarlierVersions.shared.read(v), v);
  EarlierVersions.shared.remove(v);
}

Future<void> _putBack(
  Score score,
  EarlierContent content,
  EarlierVersion version,
) async {
  final library = Library.shared;
  await library.replacePdf(score, content.pdf);
  PdfSources.shared.replaced(score.uid, version.source);
  ScoreInk.of(score.id).restorePackage(content.ink);
  final marks = marksFromJson(score.id, content.marks);
  if (content.marks[_audioCues] case final Map<Object?, Object?> cues) {
    PracticeCues.restore(score.id, cues.cast());
  }
  // Pieces that went to the Trash with their bookmarks come back as they
  // were, rather than being made again; ones already erased are made
  // again. Those deleted before this version was kept stay deleted.
  final trashedAt = {for (final t in library.trash) t.score.uid: t.deletedAt};
  for (final b in marks.bookmarks) {
    if (!b.ownItem || b.item.isEmpty) continue;
    final item = library.scoreByUid(b.item);
    if (item == null) {
      b.item = '';
    } else if (trashedAt[b.item] case final at?
        when !at.isBefore(version.changedAt)) {
      library.recover(item.id);
    }
  }
  ScoreMarks.of(score.id)
    ..copyFrom(marks)
    ..changed();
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
    libraries: from?.libraries ?? const [],
    source: v.source,
  );
  if (from != null) library.update(made.copyWith(era: from.era));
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
