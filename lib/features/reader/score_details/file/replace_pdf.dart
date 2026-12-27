import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

import '../../../../core/library/earlier_versions.dart';
import '../../../../core/library/library.dart';
import '../../../../core/library/library_import.dart';
import '../../../../core/library/pdf_pages.dart';
import '../../../../core/library/pdf_sources.dart';
import '../../../../core/library/pick_pdf.dart';
import '../../../../core/models/score.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../pages/page_editor_actions.dart';
import '../../../trash/earlier_version_actions.dart';
import '../../annotation/ink/ink_model.dart';
import '../../annotation/layers/score_layers.dart';
import '../../marks/bookmark_items.dart';
import '../../marks/piece_pages.dart';
import '../../marks/score_marks.dart';
import '../../practice/practice_cues.dart';

/// A PDF chosen to take the place of a score's.
class NewPdf {
  const NewPdf({
    required this.bytes,
    required this.pages,
    required this.source,
  });

  final Uint8List bytes;
  final int pages;
  final PdfSource source;
}

/// A chosen file that can't be a score's PDF: damaged, not a PDF, or
/// ([locked]) one that asks for a password.
class UnreadablePdf implements Exception {
  const UnreadablePdf({required this.locked});

  final bool locked;
}

/// [bytes] as a [NewPdf]. Throws an [UnreadablePdf].
Future<NewPdf> newPdf(Uint8List bytes, PdfSource source) async {
  final (:pages, :locked) = await checkPdf(bytes);
  if (pages == null) throw UnreadablePdf(locked: locked);
  return NewPdf(bytes: bytes, pages: pages, source: source);
}

/// Asks for a PDF; null when cancelled. Throws an [UnreadablePdf].
Future<NewPdf?> pickNewPdf([Future<XFile?> Function() pick = pickPdf]) async {
  final file = await pick();
  if (file == null) return null;
  return newPdf(await file.readAsBytes(), PdfSource.file(file.name));
}

/// The score whose PDF [score] shows: itself, or for a piece inside a
/// bigger PDF, the score that has it.
Score pdfOwner(Score score) => Library.shared.parentOf(score) ?? score;

/// For each of a new PDF's [pages], the page of the [old] one it takes the
/// place of, when old page 0 is new page [shift] (which may be negative:
/// the new PDF starts further on).
List<int?> matchedPages({
  required int old,
  required int pages,
  required int shift,
}) => [
  for (var i = 0; i < pages; i++)
    if (i - shift >= 0 && i - shift < old) i - shift else null,
];

/// How many of [score]'s pages have something on them that
/// [replaceScorePdf] drops, for a new PDF matched as [order].
int markedPagesLost(Score score, List<int?> order) {
  final lost = _lostPages(score, order, order);
  for (final piece in [
    ...Library.shared.itemsOf(score),
    ...Library.shared.trashedItemsOf(score),
  ]) {
    // One that loses all its pages stays as it was, in the Trash.
    final move = pieceMove(piece, order, score.pages);
    if (move == null) continue;
    final (:own, :shown, :most, from: _, to: _) = move;
    Set<int> stored() => storedPages(piece.id, measured: false);
    if (!pieceMoves(own, most, stored)) continue;
    // A piece's pages are counted from its start. Those it doesn't show
    // ([pieceOrder]) go around the book's end.
    lost.addAll([
      for (final p in _lostPages(piece, own, shown))
        (piece.from + p) % score.pages,
    ]);
  }
  return lost.length;
}

/// The pages [score] itself has something on that goes when its pages are
/// moved as [order], and its audio's page turns as [cues].
Set<int> _lostPages(Score score, List<int?> order, List<int?> cues) {
  final ink = ScoreInk.of(score.id);
  final marks = ScoreMarks.of(score.id);
  final marked = {
    for (final MapEntry(:key, :value) in ink.pages.entries)
      // Ink on a deleted layer is kept for its undo only.
      if (value.any((i) => ink.layerById(i.layer) != null)) key,
    for (final b in marks.buttons) b.page,
    for (final l in marks.links) ...[l.from, l.to],
    for (final n in marks.notes) ?n.page,
    for (final p in marks.pastes) ...[p.from, p.page],
    for (final c in marks.cuts) c.page,
    ...marks.splits.keys,
    ...marks.noStops,
  };
  return {
    ...marked.difference({...order}),
    // A bookmark stays as long as one of its pages does.
    for (final b in marks.bookmarks)
      if (movedRange(b.start, b.last, order) == null) b.start,
    ...PracticeCues.pagesOf(score.id).difference({...cues}),
  };
}

/// Whether [score], or a piece made from it (in the Trash too), has pages
/// cropped or straightened.
bool hasCrops(Score score) =>
    [
      score,
      ...Library.shared.itemsOf(score),
      ...Library.shared.trashedItemsOf(score),
    ].any((s) {
      final marks = ScoreMarks.of(s.id);
      return marks.crops.isNotEmpty || marks.angles.isNotEmpty;
    });

/// Gives [score] the PDF [to], old page 0 being its page [shift]. Ink,
/// marks and the audio's page turns follow their pages. What was measured
/// from the old pages (crops, the systems Reflow found) starts over. The
/// score as it was is kept as an earlier version, which is returned; null
/// when its PDF was missing, so there was nothing to keep.
Future<EarlierVersion?> replaceScorePdf(
  Score score,
  NewPdf to, {
  int shift = 0,
}) async {
  final library = Library.shared;
  final now = library.liveScore(score.id);
  if (now == null) throw StateError('The score is gone');
  if (!pagesInHand.add(now.id)) {
    throw StateError('Its pages are being changed');
  }
  try {
    final revision = Library.revisionOf(now.id);
    adoptStrayPieces(now);
    final before = Library.isMissing(now)
        ? null
        : await keepEarlierVersion(now, pending: true);
    // Until Undo is gone.
    final settle = undoToastDuration + const Duration(seconds: 1);
    final order = matchedPages(old: now.pages, pages: to.pages, shift: shift);
    var checked = false;
    try {
      await library.replacePdf(
        now,
        to.bytes,
        order: order,
        check: () {
          if (Library.revisionOf(now.id) != revision) {
            throw const PagesChanged();
          }
          if (library.liveScore(now.id) == null) {
            throw StateError('The score is gone');
          }
          checked = true;
        },
      );
    } on Object {
      // Nothing was replaced: a copy of what's there needn't push out an
      // older version.
      if (before != null) {
        !checked || Library.revisionOf(now.id) == revision
            ? EarlierVersions.shared.remove(before)
            : EarlierVersions.shared.written(before, settle: settle);
      }
      rethrow;
    }
    if (before != null) EarlierVersions.shared.written(before, settle: settle);
    PdfSources.shared.replaced(now.uid, to.source.copyWith(at: DateTime.now()));
    ScoreInk.of(now.id).remapPages(order);
    // Its pieces have marks of their own, in the Trash too.
    for (final piece in [
      ...Library.shared.itemsOf(now),
      ...Library.shared.trashedItemsOf(now),
    ]) {
      final marks = ScoreMarks.of(piece.id);
      if (marks.dropMeasured()) marks.changed();
    }
    ScoreMarks.of(now.id)
      ..dropMeasured()
      ..remapPages(order, had: now.pages);
    PracticeCues.remapPages(now.id, order);
    return before;
  } finally {
    pagesInHand.remove(now.id);
  }
}
