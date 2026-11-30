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
        rail(width, EncoreColors.white(0.18)),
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

/// [count] numbered segments from page [start]. Pages before [page] are
/// lit, [page] (and its partner in two-up) is white at rest and amber while
/// scrubbing.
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
      spacing: 5,
      children: [
        for (var i = start; i < start + count; i++)
          Expanded(child: _segment(i, on)),
      ],
    );
  }

  Widget _segment(int i, Color on) {
    final current = i == page || (twoUp && i == page + 1);
    final color = current
        ? on
        : i < page
        ? EncoreColors.white(0.7)
        : EncoreColors.white(0.18);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: current ? 8 : 5,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${i + 1}',
          style: EncoreText.sans(
            size: 10.5,
            weight: current ? FontWeight.w600 : FontWeight.w400,
            color: current ? on : EncoreColors.white(0.45),
          ),
        ),
      ],
    );
  }
}
