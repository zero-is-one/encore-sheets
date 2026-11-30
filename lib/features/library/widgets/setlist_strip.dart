import 'dart:math' as math;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';

/// "Setlists" section: horizontally scrolling setlist cards + "New setlist".
class SetlistStrip extends StatelessWidget {
  const SetlistStrip({required this.onOpen, required this.onNew, super.key});

  final ValueChanged<Setlist> onOpen;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Setlists', style: EncoreText.serif(size: 22)),
            ),
            Text(
              'See all',
              style: EncoreText.sans(size: 12.5, color: EncoreColors.amber),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ShaderMask(
          // Fade the right edge, like the design's `fade-r` mask.
          shaderCallback: (r) => const LinearGradient(
            colors: [Colors.black, Colors.black, Colors.transparent],
            stops: [0, 0.9, 1],
          ).createShader(r),
          blendMode: BlendMode.dstIn,
          child: SizedBox(
            height: 202,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: sampleSetlists.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 16),
              itemBuilder: (context, i) => i == sampleSetlists.length
                  ? _NewSetlistCard(onTap: onNew)
                  : _SetlistCard(
                      setlist: sampleSetlists[i],
                      onTap: () => onOpen(sampleSetlists[i]),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SetlistCard extends StatelessWidget {
  const _SetlistCard({required this.setlist, required this.onTap});

  final Setlist setlist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = setlist.active;
    final fan = setlist.scores.take(3).toList();
    return SizedBox(
      width: 208,
      child: Tap(
        onTap: onTap,
        radius: 16,
        color: active
            ? EncoreColors.amber.withValues(alpha: 0.08)
            : EncoreColors.white(0.04),
        border: Border.all(
          color: active
              ? EncoreColors.amber.withValues(alpha: 0.3)
              : EncoreColors.white(0.1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 110,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Paint outer covers first so the middle one sits on top.
                    for (final i in [0, 2, 1])
                      if (i < fan.length)
                        Positioned(
                          left: 10.0 + i * 44,
                          bottom: 0,
                          width: 66,
                          child: Transform.rotate(
                            angle: (i - 1) * 7 * math.pi / 180,
                            alignment: Alignment.bottomCenter,
                            child: ScoreCover(score: fan[i]),
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      setlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: 14, weight: FontWeight.w600),
                    ),
                  ),
                  if (active) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      height: 16,
                      decoration: BoxDecoration(
                        color: EncoreColors.amber,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          'LIVE',
                          style: EncoreText.sans(
                            size: 10,
                            weight: FontWeight.w700,
                            color: EncoreColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${setlist.scoreIds.length} scores · ${setlist.minutes} min · ${setlist.meta}',
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NewSetlistCard extends StatelessWidget {
  const _NewSetlistCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 208,
      child: DashedBox(
        child: Tap(
          onTap: onTap,
          radius: 16,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: EncoreColors.white(0.07),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Fa(
                      FontAwesomeIcons.plus,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'New setlist',
                  style: EncoreText.sans(size: 13.5, weight: FontWeight.w500),
                ),
                const SizedBox(height: 2),
                Text(
                  'Plan a gig or practice',
                  style: EncoreText.sans(
                    size: 11.5,
                    color: EncoreColors.white(0.45),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
