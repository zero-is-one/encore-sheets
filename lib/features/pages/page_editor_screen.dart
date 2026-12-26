import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/earlier_versions.dart';
import '../../core/library/library.dart';
import '../../core/library/pdf_pages.dart';
import '../../core/models/score.dart';
import '../../core/own_route.dart';
import '../../core/pdf/measured_pages.dart';
import '../../core/pdf/page_shape.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/unsaved_work.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/arriving_pdf_notice.dart';
import '../../core/widgets/missing_pdf_notice.dart';
import '../../core/widgets/score_document.dart';
import '../import/job/import_report.dart';
import '../import/paper/widgets/paper_dialog.dart';
import '../reader/marks/page_markings.dart';
import '../reader/settings/pages/ask_passcode.dart';
import '../reader/settings/restrictions.dart';
import '../reader/widgets/pdf_open_failed_notice.dart';
import '../report/problem_messages.dart';
import '../trash/earlier_version_actions.dart';
import '../trash/in_trash_toast.dart';
import 'page_draft.dart';
import 'page_editor_actions.dart';
import 'page_editor_model.dart';
import 'widgets/escape_leaves.dart';
import 'widgets/floating_toast.dart';
import 'widgets/insert_pages_menu.dart';
import 'widgets/page_action_bar.dart';
import 'widgets/page_editor_header.dart';
import 'widgets/page_grid.dart';
import 'widgets/page_thumb.dart';

/// Full-screen grid of a score's pages: drag to reorder; select to rotate,
/// duplicate, delete, extract or drag several at once; insert pages from
/// another score or a file, or blank ones. Undo steps back through it all.
/// Done writes the pages back to the score's PDF, and its ink and
/// marks follow their pages.
class PageEditorScreen extends StatelessWidget {
  const PageEditorScreen({
    required this.score,
    this.pageCount,
    this.thumbBuilder,
    super.key,
  });

  final Score score;

  /// Pages to start with when [thumbBuilder] is given (default: the
  /// score's page count). Otherwise the test PDF's page count is used.
  final int? pageCount;

  /// Draws a page; tests pass one to skip loading and rendering the PDF.
  final PageThumbBuilder? thumbBuilder;

  static Future<void> open(BuildContext context, {required Score score}) async {
    if (pagesInHand.contains(score.id)) {
      return showAppToast(context, context.l10n.pagesStillChanging);
    }
    hideToastAbout(pagesToast(score.id));
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PageEditorScreen(score: score)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final thumb = thumbBuilder;
    return Scaffold(
      backgroundColor: EncoreColors.night,
      body: thumb != null
          ? PageEditorBody(
              score: score,
              pageCount: pageCount ?? score.pages,
              thumb: thumb,
              writes: false,
            )
          : ScoreDocumentBuilder(
              score: score,
              errorBuilder: (context, _, retry) => EscapeLeaves(
                child: PdfOpenFailedNotice(score: score, onRetry: retry),
              ),
              missingBuilder: (context, {required arriving}) => EscapeLeaves(
                child: arriving
                    ? ArrivingPdfNotice(score: score)
                    : MissingPdfNotice(score: score),
              ),
              builder: (context, document) => document == null
                  ? const EscapeLeaves(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: EncoreColors.amber,
                        ),
                      ),
                    )
                  : MeasuredPages(
                      document: document,
                      builder: (context) => PageEditorBody(
                        score: score,
                        pageCount: document.pages.length,
                        aspectOf: (page) => pageAspect(document, page - 1),
                        thumb: (context, page) => _MarkedPage(
                          score: score,
                          document: document,
                          pageNumber: page,
                        ),
                      ),
                    ),
            ),
    );
  }
}

/// The editor once the pages are known: header, grid, insert menu and the
/// selection's action bar.
class PageEditorBody extends StatefulWidget {
  const PageEditorBody({
    required this.score,
    required this.pageCount,
    required this.thumb,
    this.aspectOf,
    this.writes = true,
    super.key,
  });

  final Score score;
  final int pageCount;
  final PageThumbBuilder thumb;

  /// Each source page's shape, for its thumbnail (Letter without it).
  final PageAspectOf? aspectOf;

  /// Done and Extract write PDFs (off with a test [thumb], which has no
  /// PDF behind it).
  final bool writes;

  @override
  State<PageEditorBody> createState() => _PageEditorBodyState();
}

class _PageEditorBodyState extends State<PageEditorBody> {
  /// The PDF the pages are of ([Library.revisionOf]).
  late final int _revision;

  late final _model = PageEditorModel(
    pageCount: widget.pageCount,
    scoreTitle: widget.score.title,
  );
  var _insertOpen = false;

  @override
  void initState() {
    super.initState();
    _revision = Library.revisionOf(widget.score.id);
    _inHand = pagesInHand.add(widget.score.id);
    if (!_inHand) _leaveSoon();
    if (_inHand && widget.writes) {
      _draft = PageDraft(widget.score, _model, _files, _sources);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_draft?.offer(context, _dialogs));
      });
    }
    Restrictions.shared.addListener(_locksChanged);
    UnsavedWork.savers.add(_saveNow);
  }

  /// The editor's own dialogs. An arriving file's may be over it as well,
  /// and stays when the editor closes.
  final _dialogs = OwnDialogs();

  /// The pages as they are now, should the system end the app.
  PageDraft? _draft;

  /// The score's pages are this editor's to change ([pagesInHand]).
  bool _inHand = false;

  void _letGo() {
    if (_inHand) pagesInHand.remove(widget.score.id);
    _inHand = false;
  }

  /// Something else began changing the pages while they opened here.
  void _leaveSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    showAppToast(context, context.l10n.pagesStillChanging);
    closeOwnRoute(context);
  });

  /// Rearrange locked again (the app was in the background): saves and
  /// leaves, like Done, once the app is back in front.
  void _locksChanged() {
    if (!Restrictions.shared.locksTool(LockedTool.rearrange)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route == null || !route.isActive) return;
      _dialogs.close();
      unawaited(_done());
    });
  }

  /// What Done or Extract is doing, while [_busy].
  Future<void> _working = Future.value();

  /// A link takes the editor away, or the app is closing: like Done, once
  /// it's finished with what it's doing. False if the pages couldn't be
  /// saved: they're still open here.
  Future<bool>? _saveNow() {
    if (!_busy && !_model.changed) return null;
    return () async {
      await _working;
      if (!mounted) return true;
      final route = ModalRoute.of(context);
      if (route == null || !route.isActive) return true;
      _dialogs.close();
      await _done();
      return !mounted || !route.isActive;
    }();
  }

  @override
  void dispose() {
    UnsavedWork.savers.remove(_saveNow);
    Restrictions.shared.removeListener(_locksChanged);
    _letGo();
    _draft?.close();
    _model.dispose();
    super.dispose();
  }

  /// PDFs picked to insert pages from.
  final PickedPdfs _files = {};

  /// Scores pages were inserted from, as they were each time: Undo may
  /// bring back any of those pages.
  final SourceVersions _sources = {};

  /// Writing the PDF (Done or Extract).
  bool _busy = false;

  void _insert(String label, int pages, String source) {
    _model.insertFrom(label, pages, source: source);
    setState(() => _insertOpen = false);
    showFloatingToast(context, context.l10n.pagesInserted(pages, label));
  }

  void _insertScore(Score s) {
    if (Library.isMissing(s)) {
      setState(() => _insertOpen = false);
      return showAppToast(context, context.l10n.scorePdfMissingTitle(s.title));
    }
    final source = 'score:${s.id}@${_sources.length}';
    if (versionOfSource(source) case final v?) _sources[source] = v;
    _insert(s.title, s.pages, source);
  }

  /// The title of a score with pages inserted here whose PDF has gone since.
  String? get _goneSource {
    for (final p in _model.pages) {
      final id = scoreOfSource(p.source);
      if (id == null) continue;
      final s = Library.shared.tryById(id);
      if (s == null || Library.isMissing(s)) return p.sourceLabel;
    }
    return null;
  }

  Future<void> _insertFile() async {
    setState(() => _insertOpen = false);
    // Rearrange may be open while Import is still locked.
    final open = await _dialogs.show(
      context,
      () => askPasscode(context, LockedTool.import),
    );
    if (!open || !mounted) return;
    final overlay = appOverlay(context);
    try {
      final f = await pickPdfToInsert();
      if (f == null || !mounted) return;
      _files[f.key] = f.bytes;
      _insert(f.name, f.pages, f.key);
    } on ImportFailure catch (e) {
      if (mounted) showAppToast(context, e.problem.reason(context.l10n));
    } on Object catch (e, stack) {
      showProblemToast(overlay, 'inserting a file', e, stack, (r) => r);
    }
  }

  Future<void> _insertBlank() async {
    setState(() => _insertOpen = false);
    final made = await _dialogs.show(
      context,
      () => askBlankPages(context, insert: true),
    );
    if (made == null || !mounted) return;
    final key = 'blank:${DateTime.now().microsecondsSinceEpoch}';
    _files[key] = made.pdf;
    _insert(made.paper, made.pages, key);
  }

  Future<void> _run(Future<void> Function() work) => _working = _tryRun(work);

  Future<void> _tryRun(Future<void> Function() work) async {
    setState(() => _busy = true);
    try {
      await work();
    } on PagesChanged {
      if (!mounted) return;
      showAppToast(context, context.l10n.pagesChangedMeanwhile);
      _letGo();
      closeOwnRoute(context);
    } on Object catch (e, stack) {
      if (mounted) {
        final l10n = context.l10n;
        if (_goneSource case final title?) {
          showAppToast(
            context,
            l10n.pagesSaveFailed(l10n.scorePdfMissingTitle(title)),
          );
        } else {
          showProblemToast(
            appOverlay(context),
            'saving pages',
            e,
            stack,
            l10n.pagesSaveFailed,
          );
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _extract() => _run(() async {
    if (widget.writes) {
      await extractPages(widget.score, _model, _files, _revision, _sources);
    }
    if (mounted) {
      showFloatingToast(context, _model.extractSelected(context.l10n));
    }
  });

  /// Done, Back, Android Back and Escape: writes the pages back to the
  /// score (if anything changed), offers Undo, and leaves.
  Future<void> _done() async {
    if (_busy || !_inHand) return;
    if (!_model.changed) {
      _letGo();
      closeOwnRoute(context);
      return;
    }
    await _run(() async {
      final before = widget.writes
          ? await savePageEdits(
              widget.score,
              _model,
              _files,
              revision: _revision,
              sources: _sources,
            )
          : null;
      if (!mounted) return;
      final l10n = context.l10n;
      final overlay = Overlay.of(context, rootOverlay: true);
      // Undo may come before this has slid away.
      _letGo();
      showUndoToast(context, l10n.pagesChangesSaved, () {
        if (before != null) unawaited(_undo(before, overlay, l10n));
      }, about: pagesToast(widget.score.id));
      closeOwnRoute(context);
    });
  }

  /// Undo on the toast, after the editor has closed.
  static Future<void> _undo(
    EarlierVersion before,
    OverlayState overlay,
    AppLocalizations l10n,
  ) async {
    try {
      final undone = await withPagesInHand(
        before,
        () => undoToEarlierVersion(before),
      );
      if (!undone) sayScoreDeleted(overlay, before);
    } on Object catch (e, stack) {
      showProblemToast(
        overlay,
        'undoing page changes',
        e,
        stack,
        l10n.pagesUndoFailed,
      );
    }
  }

  /// The header's Undo and Ctrl+Z (Cmd+Z): takes back the last change.
  void _stepBack() {
    if (!_busy) _model.undo();
  }

  /// Escape closes the insert menu first, then leaves like Back.
  void _escape() {
    if (_insertOpen) {
      setState(() => _insertOpen = false);
    } else {
      unawaited(_done());
    }
  }

  @override
  Widget build(BuildContext context) {
    // Every way out saves first (it can be undone from the toast).
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_done());
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _escape,
          const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
              _stepBack,
          const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _stepBack,
        },
        child: Focus(autofocus: true, child: _body(context)),
      ),
    );
  }

  Widget _body(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: _model,
        builder: (context, _) {
          final count = _model.selectedCount;
          return Stack(
            children: [
              Column(
                children: [
                  PageEditorHeader(
                    scoreTitle: widget.score.title,
                    pageCount: _model.pages.length,
                    insertOpen: _insertOpen,
                    onBack: _done,
                    onUndo: _model.canUndo ? _stepBack : null,
                    onInsert: () => setState(() => _insertOpen = !_insertOpen),
                    onDone: _done,
                  ),
                  Expanded(
                    child: PageGrid(
                      model: _model,
                      thumb: widget.thumb,
                      aspectOf: widget.aspectOf,
                      bottomInset: count > 0 ? 72 : 0,
                      onInsert: () => setState(() => _insertOpen = true),
                    ),
                  ),
                ],
              ),
              if (count > 0)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  // Out of the way while dragging: pages can be dropped, and
                  // the grid scrolls, down here.
                  child: IgnorePointer(
                    ignoring: _model.dragging,
                    child: AnimatedOpacity(
                      opacity: _model.dragging ? 0 : 1,
                      duration: const Duration(milliseconds: 120),
                      child: Center(
                        child: PageActionBar(
                          count: count,
                          onRotateLeft: () => _model.rotateSelected(-1),
                          onRotateRight: () => _model.rotateSelected(1),
                          onDuplicate: _model.duplicateSelected,
                          onDelete: _model.canDelete
                              ? _model.deleteSelected
                              : null,
                          onExtract: _busy ? () {} : _extract,
                          onClear: _model.clearSelection,
                        ),
                      ),
                    ),
                  ),
                ),
              if (_insertOpen) ...[
                Positioned.fill(
                  top: 72,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _insertOpen = false),
                  ),
                ),
                PositionedDirectional(
                  top: 64,
                  end: 12,
                  child: InsertPagesMenu(
                    currentScoreId: widget.score.id,
                    onScore: _insertScore,
                    onFile: _insertFile,
                    onBlank: _insertBlank,
                  ),
                ),
              ],
              if (_busy)
                const Positioned.fill(
                  child: ColoredBox(
                    color: Color(0x88000000),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: EncoreColors.amber,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Page [pageNumber] (1-based) of the score's PDF with its markings.
class _MarkedPage extends StatelessWidget {
  const _MarkedPage({
    required this.score,
    required this.document,
    required this.pageNumber,
  });

  final Score score;
  final PdfDocument document;
  final int pageNumber;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      PdfPageView(
        document: document,
        pageNumber: pageNumber,
        decoration: const BoxDecoration(color: Colors.white),
      ),
      PageMarkings(scoreId: score.id, document: document, page: pageNumber - 1),
    ],
  );
}
