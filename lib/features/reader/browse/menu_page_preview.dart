import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/pdf/measured_pages.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_document.dart';
import '../marks/page_markings.dart';
import '../reader_models.dart';
import '../score_view/score_page.dart';

/// A score's pages inside a row's menu, one at a time: arrows over the
/// page's sides (or a sideways swipe) step through it, "Page 2 of 3" sits
/// on it near the bottom, and a tap on the page opens the score there
/// ([onOpen]). The page rests on the bottom edge of its space.
class MenuPagePreview extends StatefulWidget {
  const MenuPagePreview({
    required this.score,
    required this.page,
    required this.onPage,
    required this.onOpen,
    this.paper = Paper.white,
    super.key,
  });

  final Score score;
  final Paper paper;

  /// 0-based page showing; [onPage] asks for another.
  final int page;
  final ValueChanged<int> onPage;

  /// The page was tapped: open the score on [page].
  final VoidCallback onOpen;

  @override
  State<MenuPagePreview> createState() => _MenuPagePreviewState();
}

class _MenuPagePreviewState extends State<MenuPagePreview> {
  int _count = 0;

  void _go(int p) {
    if (_count == 0) return;
    final next = p.clamp(0, _count - 1);
    if (next != widget.page) widget.onPage(next);
  }

  @override
  Widget build(BuildContext context) => ScoreDocumentBuilder(
    score: widget.score,
    builder: (context, doc) => doc == null
        ? const Center(
            child: CircularProgressIndicator(color: EncoreColors.amber),
          )
        : _content(doc),
  );

  Widget _content(PdfDocument doc) {
    _count = doc.pages.length;
    if (_count == 0) return const SizedBox.shrink();
    final page = widget.page.clamp(0, _count - 1);
    return MeasuredPages(document: doc, builder: (_) => _sheet(doc, page));
  }

  /// "Page 2 of 3", on the page near its bottom edge.
  Widget _pageOf(int page) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: EncoreColors.ink.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      context.l10n.detailsPageOf(page + 1, _count),
      style: EncoreText.sans(size: 11.5, color: Colors.white),
    ),
  );

  Widget _sheet(PdfDocument doc, int page) {
    final l10n = context.l10n;
    Widget arrow(IconData icon, String tip, int to, bool can) => Tooltip(
      message: tip,
      child: RoundIconButton(
        icon: icon,
        size: 44,
        iconSize: 16,
        background: EncoreColors.ink.withValues(alpha: can ? 0.6 : 0.25),
        foreground: can ? Colors.white : EncoreColors.white(0.35),
        onTap: can ? () => _go(to) : null,
      ),
    );
    // On the bottom edge, level with the menu's Open button.
    return Align(
      alignment: Alignment.bottomCenter,
      child: AspectRatio(
        aspectRatio: pageAspect(doc, page),
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: widget.onOpen,
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v < -200) _go(page + 1);
                  if (v > 200) _go(page - 1);
                },
                // No key per page: the last page stays up until the next
                // is drawn.
                child: ScorePage(
                  document: doc,
                  pageNumber: page + 1,
                  paper: widget.paper,
                  shadow: true,
                  overlay: PageMarkings(
                    scoreId: widget.score.id,
                    document: doc,
                    page: page,
                    paper: widget.paper,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: IgnorePointer(child: _pageOf(page)),
              ),
            ),
            if (_count > 1) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 4),
                  child: arrow(
                    TablerIcons.chevron_left,
                    l10n.settingsActionPrevious,
                    page - 1,
                    page > 0,
                  ),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: arrow(
                    TablerIcons.chevron_right,
                    l10n.settingsActionNext,
                    page + 1,
                    page < _count - 1,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
