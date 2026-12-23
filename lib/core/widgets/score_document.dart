import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../known_problem.dart';
import '../library/library.dart';
import '../models/score.dart';
import '../pdf/document_builder.dart';
import '../storage/pending_files.dart';
import 'arriving_pdf_notice.dart';
import 'missing_pdf_notice.dart';

/// Opens [score]'s PDF and builds with it. The document is null while it
/// loads, which it doesn't when something already holds it open (as the
/// reader does for a setlist's other pieces). A PDF that's missing from
/// the library folder shows [MissingPdfNotice] (or [ArrivingPdfNotice])
/// instead, or what [missingBuilder] makes. One that fails to
/// open (damaged, password protected, still copying) builds [errorBuilder]
/// when given; without one, [builder] keeps getting null.
class ScoreDocumentBuilder extends StatefulWidget {
  const ScoreDocumentBuilder({
    required this.score,
    required this.builder,
    this.errorBuilder,
    this.missingBuilder,
    super.key,
  });

  final Score score;
  final PdfDocumentViewBuilderFunction builder;
  final DocumentErrorBuilder? errorBuilder;

  /// Builds in place of the notices for a PDF that isn't here: still
  /// [arriving], or missing.
  final Widget Function(BuildContext context, {required bool arriving})?
  missingBuilder;

  @override
  State<ScoreDocumentBuilder> createState() => _ScoreDocumentBuilderState();
}

class _ScoreDocumentBuilderState extends State<ScoreDocumentBuilder> {
  Future<void>? _checking;

  /// The PDF was missing as this last built. Looked for again, it still
  /// shows as missing meanwhile.
  bool _missing = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void didUpdateWidget(ScoreDocumentBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.score.id != widget.score.id ||
        oldWidget.score.file != widget.score.file ||
        oldWidget.score.parent != widget.score.parent) {
      _checking = null;
      _missing = false;
    }
    _check();
  }

  void _check() {
    if (Library.fileChecked(widget.score)) {
      _checking = null;
    } else if (_checking == null) {
      final check = _checking = Library.warmFiles([widget.score]);
      check.whenComplete(() {
        if (mounted && identical(_checking, check)) {
          setState(() => _checking = null);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking != null && !_missing) return widget.builder(context, null);
    final score = widget.score;
    _missing = Library.isMissing(score);
    if (ArrivingScores.has(score)) {
      ArrivingScores.hurry(score);
      // Opens by itself once it has come.
      return ListenableBuilder(
        listenable: PendingFiles.shared,
        builder: (context, _) => ArrivingScores.has(score)
            ? widget.missingBuilder?.call(context, arriving: true) ??
                  ArrivingPdfNotice(score: score)
            : _document(score),
      );
    }
    return _document(score);
  }

  Widget _document(Score score) {
    return Library.isMissing(score)
        ? widget.missingBuilder?.call(context, arriving: false) ??
              MissingPdfNotice(score: score)
        : DocumentBuilder(
            documentRef: scoreDocumentRef(score),
            builder: widget.builder,
            errorBuilder: widget.errorBuilder,
          );
  }
}

/// [score]'s PDF belongs in the library folder and isn't there
/// ([Library.isMissing]).
class MissingPdfException implements KnownProblem {
  const MissingPdfException(this.score);

  final Score score;

  @override
  String toString() => 'The PDF of "${score.title}" is missing';
}

/// The shared reference to [score]'s PDF (its file in the library folder,
/// or the bundled test score). pdfrx keeps one open document per key, and
/// everything listening to it shares that document. The key includes the
/// revision, so after a page edit the new file is opened.
///
/// An item opens its parent's PDF holding only its own pages, so to the
/// reader it is a score like any other.
PdfDocumentRef scoreDocumentRef(Score score) {
  if (Library.isMissing(score)) {
    // Fails to open, rather than showing other music in its place.
    return PdfDocumentRefByLoader(
      (_) => throw MissingPdfException(score),
      key: PdfDocumentRefKey('missing:${score.id}'),
    );
  }
  final path = Library.pathOf(score);
  if (score.isItem) {
    final parent = Library.shared.parentOf(score);
    final source = path ?? Library.assetOf(score);
    return PdfDocumentRefByLoader(
      (_) => openScoreDocument(score),
      key: PdfDocumentRefKey(source, [
        Library.revisionOf(parent?.id ?? score.id),
        score.from,
        score.to,
      ]),
    );
  }
  final revision = [Library.revisionOf(score.id)];
  if (path != null) {
    return PdfDocumentRefFile(path, key: PdfDocumentRefKey(path, revision));
  }
  final asset = Library.assetOf(score);
  return PdfDocumentRefAsset(asset, key: PdfDocumentRefKey(asset, revision));
}

/// Opens [score]'s PDF for work outside a widget (export, search, page
/// edits): an item's holds only its pages. Dispose the document when done.
Future<PdfDocument> openScoreDocument(Score score) async {
  if (Library.isMissing(score)) throw MissingPdfException(score);
  final path = Library.pathOf(score);
  final doc = path == null
      ? await PdfDocument.openAsset(Library.assetOf(score))
      : await PdfDocument.openFile(path);
  if (score.isItem) {
    final (from, to) = itemPages(score, doc.pages.length);
    doc.pages = doc.pages.sublist(from, to + 1);
    _firstPages[doc] = from;
  }
  return doc;
}

/// The first page an item's document holds of its parent's PDF (0-based).
final _firstPages = Expando<int>();

/// The 0-based page of [document] that [dest], from its links or outline,
/// goes to. The PDF counts all its pages there, also those an item's
/// document leaves out: null when it goes to one of those.
int? pageOfDest(PdfDocument document, PdfDest dest) {
  final page = dest.pageNumber - 1 - (_firstPages[document] ?? 0);
  return page < 0 || page >= document.pages.length ? null : page;
}

/// [item]'s pages within a parent of [count] pages, kept inside it (the
/// parent may have lost pages since).
(int, int) itemPages(Score item, int count) {
  final from = item.from.clamp(0, count - 1);
  return (from, item.to.clamp(from, count - 1));
}
