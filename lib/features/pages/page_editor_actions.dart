import 'dart:typed_data';

import '../../core/known_problem.dart';
import '../../core/library/earlier_versions.dart';
import '../../core/library/library.dart';
import '../../core/library/library_import.dart';
import '../../core/library/pdf_pages.dart';
import '../../core/library/pick_pdf.dart';
import '../../core/sample_data/sample_library.dart';
import '../../core/widgets/app_toast.dart';
import '../import/job/import_report.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/marks/bookmark_items.dart';
import '../reader/marks/piece_pages.dart';
import '../reader/marks/score_marks.dart';
import '../reader/practice/practice_cues.dart';
import '../trash/earlier_version_actions.dart';
import 'page_editor_model.dart';
import 'turn_marks.dart';

/// PDF files picked with Insert › From a file, by source key.
typedef PickedPdfs = Map<String, Uint8List>;

/// Scores (ids) whose pages are being rearranged, in the editor, by an AI
/// assistant, or as an earlier version is put back: only one at a time may,
/// as each works from the pages as they were when it started.
final pagesInHand = <int>{};

/// Runs [change], which puts [v] back in its score, with that score's pages
/// in hand.
Future<T> withPagesInHand<T>(
  EarlierVersion v,
  Future<T> Function() change,
) async {
  final id = scoreOfVersion(v)?.id;
  if (id == null) return change();
  if (!pagesInHand.add(id)) throw StateError('Its pages are being changed');
  try {
    return await change();
  } finally {
    pagesInHand.remove(id);
  }
}

/// What a toast offering Undo for score [id]'s changed pages is about. The
/// editor hides it when it opens: Undo would change the pages under it.
Object pagesToast(int id) => (pagesOf: id);

/// A score's PDF was replaced (by a sync) while its pages were being
/// rearranged: the page numbers are those of the PDF before.
class PagesChanged implements KnownProblem {
  const PagesChanged();
}

/// Throws [PagesChanged] unless score [id] still has the PDF it had at
/// [revision], and the ones pages are taken from theirs ([sources]).
void _checkPages(int id, int revision, SourceVersions sources) {
  if (Library.revisionOf(id) != revision ||
      sources.entries.any((e) => versionOfSource(e.key) != e.value)) {
    throw const PagesChanged();
  }
}

/// The pages of other scores that were picked from, by [PagePick.source].
typedef SourceVersions = Map<String, DocumentVersion>;

/// What [source] shows now; null unless it's another score.
DocumentVersion? versionOfSource(String source) {
  final id = scoreOfSource(source);
  final s = id == null ? null : Library.shared.tryById(id);
  return s == null ? null : documentVersion(s);
}

/// [versionOfSource] for each source of [picks].
SourceVersions versionsOf(List<PagePick> picks) => {
  for (final p in picks) p.source: ?versionOfSource(p.source),
};

/// Those of [sources] that [picks] still take pages from.
SourceVersions _only(SourceVersions sources, List<PagePick> picks) {
  final used = {for (final p in picks) p.source};
  return {
    for (final e in sources.entries)
      if (used.contains(e.key)) e.key: e.value,
  };
}

/// Rewrites [score]'s PDF as the editor has it: see [rewritePages].
Future<EarlierVersion> savePageEdits(
  Score score,
  PageEditorModel model,
  PickedPdfs files, {
  int? revision,
  SourceVersions? sources,
}) => rewritePages(
  score,
  model.picks,
  files: files,
  revision: revision,
  sources: sources,
  // Until Undo is gone.
  settle: undoToastDuration + const Duration(seconds: 1),
);

/// Rewrites [score]'s PDF as [picks], and moves its ink, marks and
/// audio's page turns to follow their pages. The score as it was goes to the Trash: returns that
/// version, for Undo ([undoToEarlierVersion]). See [EarlierVersions.keep]
/// for [settle]. The ink and marks of its pieces move too, those in the
/// Trash included. There must be a page left, and the score must be in the
/// library: one in the Trash is only changed once it is recovered. The
/// picks are of the PDF the score had at [revision] ([Library.revisionOf];
/// now, without it), and the scores in [sources] had then: throws
/// [PagesChanged] when one has another by the time this one is written.
Future<EarlierVersion> rewritePages(
  Score score,
  List<PagePick> picks, {
  PickedPdfs files = const {},
  Duration settle = Duration.zero,
  int? revision,
  SourceVersions? sources,
}) async {
  if (picks.isEmpty) throw ArgumentError.value(picks, 'picks', 'no pages');
  final from = revision ?? Library.revisionOf(score.id);
  final others = _only(sources ?? versionsOf(picks), picks);
  _checkPages(score.id, from, others);
  final library = Library.shared;
  Score live() =>
      library.liveScore(score.id) ?? (throw StateError('The score is gone'));
  final now = live();
  final turns = [for (final p in picks) p.quarterTurns % 4];
  final turned = turns.any((t) => t != 0);
  final aspects = turned ? await pageAspects(now) : const <double>[];
  final bytes = await assemblePdf(now, picks, files: files);
  live();
  adoptStrayPieces(now);
  letGoOfInk(now);
  final before = await keepEarlierVersion(
    now,
    // It pushes out none until the pages are written.
    settle: settle == Duration.zero ? const Duration(minutes: 1) : settle,
  );
  // Inserted pages have no ink or marks of this score's.
  final order = [for (final p in picks) p.source == 'self' ? p.page - 1 : null];
  var checked = false;
  try {
    await library.replacePdf(
      now,
      bytes,
      order: order,
      check: () {
        _checkPages(score.id, from, others);
        live();
        checked = true;
      },
    );
  } on Object {
    // Nothing was replaced: a copy of what's there needn't push out an
    // older version.
    if (!checked || Library.revisionOf(score.id) == from) {
      EarlierVersions.shared.remove(before);
    }
    rethrow;
  }
  if (settle == Duration.zero) EarlierVersions.shared.trim();
  // Again, for what was begun while the PDF was written.
  letGoOfInk(now);
  final starts = {
    for (final i in [...library.itemsOf(now), ...library.trashedItemsOf(now)])
      if (movedRange(i.from, i.to, order) != null) i.id: i.from,
  };
  ScoreInk.of(score.id).remapPages(order);
  ScoreMarks.of(score.id).remapPages(order, had: now.pages);
  PracticeCues.remapPages(score.id, order);
  if (turned) {
    turnScoreInk(ScoreInk.of(score.id), order, turns, aspects);
    turnScoreMarks(ScoreMarks.of(score.id), turns);
    for (final MapEntry(key: id, value: from) in starts.entries) {
      final piece = library.tryById(id);
      if (piece == null) continue;
      // From its start on, and then what it keeps for pages before that.
      List<T> fromStart<T>(List<T> all, int start) => [
        ...all.skip(start),
        ...all.take(start),
      ];
      final own = fromStart(turns, piece.from);
      if (own.take(piece.pages).every((t) => t == 0) &&
          storedPages(id).every((p) => p >= own.length || own[p] == 0)) {
        continue;
      }
      turnScoreInk(
        ScoreInk.of(id),
        pieceOrder(order, piece.from, from, count: now.pages),
        own,
        fromStart(aspects, from),
      );
      turnScoreMarks(ScoreMarks.of(id), own);
    }
  }
  return before;
}

/// Makes a new score of the selected pages, named [model.extractName]. See
/// [rewritePages] for [revision] and [sources].
Future<Score> extractPages(
  Score score,
  PageEditorModel model,
  PickedPdfs files,
  int revision,
  SourceVersions sources,
) async {
  final others = _only(sources, model.selectedPicks);
  _checkPages(score.id, revision, others);
  final library = Library.shared;
  final bytes = await assemblePdf(score, model.selectedPicks, files: files);
  _checkPages(score.id, revision, others);
  final title = model.extractName;
  final made = await library.importPdf(
    bytes,
    fileName: '$title.pdf',
    title: title,
    // In the same libraries, also when all are showing.
    libraries: library.liveScore(score.id)?.libraries ?? const [],
  );
  library.update(
    made.copyWith(
      composer: score.composer,
      era: score.era,
      tags: score.tags,
      categories: score.categories,
    ),
  );
  return made;
}

/// Asks for a PDF to insert pages from; null when cancelled. Throws
/// [ImportFailure] for one that doesn't open: with it in, the pages
/// couldn't be saved.
Future<({String key, String name, int pages, Uint8List bytes})?>
pickPdfToInsert() async {
  final f = await pickPdf();
  if (f == null) return null;
  final bytes = await f.readAsBytes();
  final (:pages, :locked) = await checkPdf(bytes);
  if (pages == null) {
    throw ImportFailure(
      locked ? ImportProblem.passwordProtected : ImportProblem.unreadable,
    );
  }
  return (
    key: 'file:${DateTime.now().microsecondsSinceEpoch}',
    name: f.name,
    pages: pages,
    bytes: bytes,
  );
}
