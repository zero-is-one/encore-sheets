import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../core/models/score.dart';
import '../../core/theme/encore_colors.dart';
import '../reader/reader_models.dart';
import 'page_editor_model.dart';
import 'widgets/floating_toast.dart';
import 'widgets/insert_pages_menu.dart';
import 'widgets/page_action_bar.dart';
import 'widgets/page_editor_header.dart';
import 'widgets/page_grid.dart';

/// Full-screen grid of a score's pages: drag to reorder; select to rotate,
/// duplicate, delete or extract; insert pages from another score or a
/// file. Prototype: the test PDF stands in for every score and nothing is
/// saved.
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

  static Future<void> open(BuildContext context, {required Score score}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PageEditorScreen(score: score)),
      );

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
            )
          : PdfDocumentViewBuilder.asset(
              testScoreAsset,
              builder: (context, document) => document == null
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: EncoreColors.amber,
                      ),
                    )
                  : PageEditorBody(
                      score: score,
                      pageCount: document.pages.length,
                      thumb: (context, page) => PdfPageView(
                        document: document,
                        pageNumber: page,
                        decoration: const BoxDecoration(color: Colors.white),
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
    super.key,
  });

  final Score score;
  final int pageCount;
  final PageThumbBuilder thumb;

  @override
  State<PageEditorBody> createState() => _PageEditorBodyState();
}

class _PageEditorBodyState extends State<PageEditorBody> {
  late final _model = PageEditorModel(
    pageCount: widget.pageCount,
    scoreTitle: widget.score.title,
  );
  var _insertOpen = false;

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  void _insert(String source, int pages) {
    _model.insertFrom(source, pages);
    setState(() => _insertOpen = false);
    showFloatingToast(
      context,
      'Inserted $pages ${pages == 1 ? 'page' : 'pages'} from $source',
    );
  }

  @override
  Widget build(BuildContext context) {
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
                    onBack: () => Navigator.of(context).maybePop(),
                    onInsert: () => setState(() => _insertOpen = !_insertOpen),
                    onDone: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: PageGrid(
                      model: _model,
                      thumb: widget.thumb,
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
                  child: Center(
                    child: PageActionBar(
                      count: count,
                      onRotateLeft: () => _model.rotateSelected(-1),
                      onRotateRight: () => _model.rotateSelected(1),
                      onDuplicate: _model.duplicateSelected,
                      onDelete: _model.deleteSelected,
                      onExtract: () =>
                          showFloatingToast(context, _model.extractSelected()),
                      onClear: _model.clearSelection,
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
                Positioned(
                  top: 64,
                  right: 12,
                  child: InsertPagesMenu(
                    currentScoreId: widget.score.id,
                    onInsert: _insert,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
