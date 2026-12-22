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

/// A score's pages inside a row's menu, one at a time, in a dark inset:
/// the page is centered above a row of ‹ dots › that steps through it
/// (a sideways swipe on the page does too). Long scores show
/// "12 / 40" in place of the dots; a one-page score shows just the page.
/// It is only for looking: the menu's
/// Open starts on page 1.
class MenuPagePreview extends StatefulWidget {
  const MenuPagePreview({
    required this.score,
    required this.page,
    required this.onPage,
    this.paper = Paper.white,
    super.key,
  });

  final Score score;
  final Paper paper;

  /// 0-based page showing; [onPage] asks for another.
  final int page;
  final ValueChanged<int> onPage;

  /// The dark inset the page sits in (the setlist's running order too).
  static const well = Color(0xFF0B0C10);

  /// Longer scores show "12 / 40" under the page instead of dots.
  static const maxDots = 12;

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
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: MenuPagePreview.well,
      borderRadius: BorderRadius.circular(12),
    ),
    child: ScoreDocumentBuilder(
      score: widget.score,
      builder: (context, doc) => doc == null
          ? const Center(
              child: CircularProgressIndicator(color: EncoreColors.amber),
            )
          : _content(doc),
      // Won't open: opening the score says why.
      errorBuilder: (_, _, _) => Center(
        child: AppIcon(
          TablerIcons.file_alert,
          size: 32,
          color: EncoreColors.iconFaint,
        ),
      ),
    ),
  );

  Widget _content(PdfDocument doc) {
    _count = doc.pages.length;
    if (_count == 0) return const SizedBox.shrink();
    final page = widget.page.clamp(0, _count - 1);
    return MeasuredPages(document: doc, builder: (_) => _sheet(doc, page));
  }

  /// Under the page: a dot per page, the one showing in amber, or
  /// "12 / 40" when there are too many for dots.
  Widget _where(int page) {
    final l10n = context.l10n;
    final label = l10n.detailsPageOf(page + 1, _count);
    final Widget shown = _count <= MenuPagePreview.maxDots
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < _count; i++)
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == page
                        ? EncoreColors.amber
                        : EncoreColors.iconFaint,
                  ),
                ),
            ],
          )
        : Text(
            l10n.menuPreviewPageShort(page + 1, _count),
            style: EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.textSecondary,
            ),
          );
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Tooltip(message: label, child: shown),
    );
  }

  /// A small round arrow, with a full-size spot to tap around it.
  Widget _arrow(IconData icon, String tip, int to, bool can) => Tooltip(
    message: tip,
    child: Semantics(
      button: true,
      enabled: can,
      label: tip,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: can ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: can ? () => _go(to) : null,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: can ? EncoreColors.fillRaised : EncoreColors.fillFaint,
                ),
                child: Center(
                  child: AppIcon(
                    icon,
                    size: 14,
                    color: can ? Colors.white : EncoreColors.iconFaint,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _sheet(PdfDocument doc, int page) {
    final l10n = context.l10n;
    final sheet = AspectRatio(
      aspectRatio: pageAspect(doc, page),
      child: GestureDetector(
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -200) _go(page + 1);
          if (v > 200) _go(page - 1);
        },
        // No key per page: the last page stays up until the next is drawn.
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
    );
    // A single page has nowhere to step to: no arrows or dot, the page
    // centered in the whole inset.
    if (_count == 1) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Center(child: sheet),
      );
    }
    return Column(
      children: [
        // The page sits centered in the space above the arrows, so a
        // landscape page gets even room above and below.
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
            child: Center(child: sheet),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              _arrow(
                TablerIcons.chevron_left,
                l10n.settingsActionPrevious,
                page - 1,
                page > 0,
              ),
              Expanded(child: Center(child: _where(page))),
              _arrow(
                TablerIcons.chevron_right,
                l10n.settingsActionNext,
                page + 1,
                page < _count - 1,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
