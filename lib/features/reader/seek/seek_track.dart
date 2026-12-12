import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'seek_scrub.dart';

/// The seek bar's track: numbered page segments while [SeekScrub.zoomed]
/// (short scores, or the magnifier), otherwise a plain line with a knob.
/// See [SeekScrub] for when each shows.
class SeekTrack extends StatelessWidget {
  const SeekTrack({
    required this.scrub,
    required this.page,
    required this.twoUp,
    super.key,
  });

  final SeekScrub scrub;

  /// The page to mark: the scrub target while scrubbing, else the current.
  final int page;
  final bool twoUp;

  @override
  Widget build(BuildContext context) {
    final scrubbing = scrub.target != null;
    // Pages run left to right in every language: the pills' order must
    // match [SeekScrub]'s physical x, even in a right-to-left app.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: _track(scrubbing),
    );
  }

  Widget _track(bool scrubbing) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 160),
      child: scrub.zoomed
          ? _Segments(
              key: const ValueKey('segments'),
              start: scrub.windowStart(page),
              count: scrub.segments,
              page: page,
              twoUp: twoUp,
              scrubbing: scrubbing,
            )
          : LayoutBuilder(
              key: const ValueKey('line'),
              builder: (context, box) => _Line(
                x: scrub.xOf(page, box.maxWidth),
                width: box.maxWidth,
                scrubbing: scrubbing,
              ),
            ),
    );
  }
}

/// Plain line, white up to the knob, for long scores at rest and while
/// scrubbing coarsely.
class _Line extends StatelessWidget {
  const _Line({required this.x, required this.width, required this.scrubbing});

  final double x;
  final double width;
  final bool scrubbing;

  @override
  Widget build(BuildContext context) {
    Widget rail(double w, Color color) => Container(
      width: w,
      height: 3,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.centerLeft,
      children: [
        rail(width, EncoreColors.fillStrong),
        rail(x, Colors.white),
        Positioned(
          left: x - 10,
          child: AnimatedScale(
            scale: scrubbing ? 1.3 : 1,
            duration: const Duration(milliseconds: 150),
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x8C000000),
                    blurRadius: 12,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// [count] numbered page pills from page [start]. [page] (and its partner
/// in two-up) is filled, white at rest and amber while scrubbing. Pages
/// before it are a shade brighter than the pages after it.
class _Segments extends StatelessWidget {
  const _Segments({
    required this.start,
    required this.count,
    required this.page,
    required this.twoUp,
    required this.scrubbing,
    super.key,
  });

  final int start;
  final int count;
  final int page;
  final bool twoUp;
  final bool scrubbing;

  @override
  Widget build(BuildContext context) {
    final on = scrubbing ? EncoreColors.amber : Colors.white;
    return Row(
      spacing: 6,
      children: [
        for (var i = start; i < start + count; i++)
          Expanded(child: _pill(i, on)),
      ],
    );
  }

  Widget _pill(int i, Color on) {
    final current = i == page || (twoUp && i == page + 1);
    final past = i < page;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: current
            ? on
            : (past ? EncoreColors.fillStrong : EncoreColors.fillRaised),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Text(
        '${i + 1}',
        maxLines: 1,
        style: EncoreText.sans(
          size: TextSize.caption,
          weight: current ? FontWeight.w600 : FontWeight.w400,
          color: current
              ? EncoreColors.ink
              : (past ? EncoreColors.textSecondary : EncoreColors.textMuted),
        ),
      ),
    );
  }
}
