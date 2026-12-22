import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../marks/page_markings.dart';
import '../reader_models.dart';
import '../score_view/score_page.dart';

/// Page preview shown above the seek bar while dragging: the page itself,
/// its page number(s) and a label (bookmark name, or the setlist piece).
class SeekPreview extends StatelessWidget {
  const SeekPreview({
    required this.document,
    required this.documentPage,
    required this.scoreId,
    required this.index,
    required this.count,
    required this.twoUp,
    required this.paper,
    this.bookmark,
    super.key,
  });

  final String? bookmark;
  final PdfDocument document;

  /// 0-based page of [document] to show.
  final int documentPage;

  /// The score the page belongs to, whose markings it shows.
  final int scoreId;

  /// 0-based position along the seek bar's [count] pages.
  final int index;
  final int count;
  final bool twoUp;
  final Paper paper;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 128,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x8C000000),
                  blurRadius: 40,
                  offset: Offset(0, 18),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: ScorePage(
                document: document,
                pageNumber: documentPage + 1,
                paper: paper,
                overlay: PageMarkings(
                  scoreId: scoreId,
                  document: document,
                  page: documentPage,
                  paper: paper,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          FrostedPanel(
            radius: 12,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
              children: [
                Text(
                  // The last page of an odd count shows alone.
                  twoUp && index + 2 <= count
                      ? context.l10n.seekBarPreviewPages(
                          index + 1,
                          index + 2,
                          count,
                        )
                      : context.l10n.seekBarPreviewPage(index + 1, count),
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w600,
                  ),
                ),
                if (bookmark case final b?)
                  Text(
                    b,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
