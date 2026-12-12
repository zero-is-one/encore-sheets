import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'page_markings.dart';
import 'placing_tap_catcher.dart';

/// Where a link lands, picked with both ends in view (a wide landscape
/// window): the start's page on the left with its circle, the page it may
/// land on (from the page strip) on the right, where a tap places the
/// landing. No turning back and forth.
class LandingPicker extends StatelessWidget {
  const LandingPicker({
    required this.document,
    required this.scoreId,
    required this.start,
    required this.landingPage,
    required this.color,
    required this.onPlace,
    super.key,
  });

  final PdfDocument document;

  /// The score being marked up, whose markings the pages show.
  final int scoreId;
  final ({int page, Offset at}) start;
  final int landingPage;
  final Color color;

  /// A tap on the landing page at a point (page fractions).
  final void Function(int page, Offset at) onPlace;

  /// Wide and landscape enough for two pages side by side.
  static bool fits(Size size) => size.width >= 900 && size.width > size.height;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          Expanded(
            child: _side(
              l10n.marksPickerStart(start.page + 1),
              _page(start.page, marker: start.at),
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: _side(
              l10n.marksPickerLanding(landingPage + 1),
              _page(
                landingPage,
                key: ValueKey(landingPage),
                catcher: PlacingTapCatcher(
                  onPlace: (at) => onPlace(landingPage, at),
                ),
              ),
              on: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _side(String label, Widget page, {bool on = false}) => Column(
    children: [
      Text(
        label,
        style: EncoreText.sans(
          size: TextSize.callout,
          weight: FontWeight.w600,
          color: on ? EncoreColors.amber : EncoreColors.textSecondary,
        ),
      ),
      const SizedBox(height: 8),
      Expanded(child: Center(child: page)),
    ],
  );

  Widget _page(int i, {Offset? marker, Widget? catcher, Key? key}) =>
      AspectRatio(
        key: key,
        aspectRatio: pageAspect(document, i),
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            fit: StackFit.expand,
            children: [
              PdfPageView(
                document: document,
                pageNumber: i + 1,
                decoration: const BoxDecoration(color: Colors.white),
              ),
              PageMarkings(scoreId: scoreId, document: document, page: i),
              if (marker case final m?)
                Positioned(
                  left: m.dx * box.maxWidth - 14,
                  top: m.dy * box.maxHeight - 14,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.6),
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 2),
                    ),
                  ),
                ),
              ?catcher,
            ],
          ),
        ),
      );
}
