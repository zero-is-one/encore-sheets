import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../sample_data/sample_library.dart';
import '../theme/encore_theme.dart';
import 'paper_cover_content.dart';

/// A printed-edition style cover for a score (3:4). Drawn at a fixed design
/// size and scaled to fit, so it looks identical from tiny list thumbnails to
/// large grid cards.
class ScoreCover extends StatelessWidget {
  const ScoreCover({required this.score, this.shadow = true, super.key});

  final Score score;
  final bool shadow;

  /// Design unit: 1em = 10 logical px; the cover is 18.6em x 24.8em, which is
  /// the reference design's grid card (177px wide at 9.5px per em).
  static const double em = 10;
  static const double _w = 186;
  static const double _h = 248;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: LayoutBuilder(
        builder: (context, box) {
          final k = box.maxWidth / _w;
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(0.6 * em * k),
              boxShadow: shadow
                  ? [
                      BoxShadow(
                        color: const Color(0x73000000),
                        offset: Offset(0, 0.9 * em * k),
                        blurRadius: 2 * em * k,
                      ),
                    ]
                  : null,
            ),
            child: FittedBox(
              child: SizedBox(width: _w, height: _h, child: _CoverArt(score)),
            ),
          );
        },
      ),
    );
  }
}

class _Palette {
  const _Palette(this.bg, this.fg);
  final Color bg;
  final Color fg;
}

const _palettes = {
  CoverStyle.henle: _Palette(Color(0xFFB9CEE2), Color(0xFF1D3557)),
  CoverStyle.peters: _Palette(Color(0xFF1F4D3F), Color(0xFFEFE2BD)),
  CoverStyle.schirmer: _Palette(Color(0xFFE9C54A), Color(0xFF1B1B1B)),
  CoverStyle.burgundy: _Palette(Color(0xFF6D1F2B), Color(0xFFECD39C)),
  CoverStyle.navy: _Palette(Color(0xFF1F2C44), Color(0xFFEFE6D2)),
  CoverStyle.paper: _Palette(Color(0xFFFBF8F0), Color(0xFF1D1D1F)),
};

/// The edition line printed at the foot of a [style] cover ('' for none).
String _foot(AppLocalizations l10n, CoverStyle style) => switch (style) {
  CoverStyle.henle => l10n.coverFootUrtext,
  CoverStyle.peters => l10n.coverFootPianoSolo,
  CoverStyle.schirmer => l10n.coverFootClassics,
  CoverStyle.burgundy => l10n.coverFootEncoreEdition,
  CoverStyle.navy => l10n.coverFootPiano,
  CoverStyle.paper => '',
};

class _CoverArt extends StatelessWidget {
  const _CoverArt(this.score);

  final Score score;

  static const double em = ScoreCover.em;

  @override
  Widget build(BuildContext context) {
    final p = _palettes[score.cover]!;
    final style = score.cover;
    final foot = _foot(context.l10n, style);
    return ClipRRect(
      borderRadius: BorderRadius.circular(0.6 * em),
      child: Container(
        color: p.bg,
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(0.6 * em),
          border: Border.all(color: const Color(0x0DFFFFFF)),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (style == CoverStyle.peters)
              Positioned.fill(
                left: 0.75 * em,
                top: 0.75 * em,
                right: 0.75 * em,
                bottom: 0.75 * em,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xD9D6B160)),
                    borderRadius: BorderRadius.circular(0.25 * em),
                  ),
                ),
              ),
            if (style == CoverStyle.burgundy) ...[
              for (final inset in [0.7 * em, 0.7 * em + 2])
                Positioned.fill(
                  left: inset,
                  top: inset,
                  right: inset,
                  bottom: inset,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xB3ECD39C)),
                      borderRadius: BorderRadius.circular(0.2 * em),
                    ),
                  ),
                ),
            ],
            if (style == CoverStyle.schirmer)
              const Positioned(
                left: 0,
                right: 0,
                top: ScoreCover._h * 0.18,
                height: 0.35 * em,
                child: ColoredBox(color: Color(0xD91B1B1B)),
              ),
            if (style == CoverStyle.paper)
              PaperCoverContent(score: score, color: p.fg)
            else
              _EditionContent(score: score, palette: p),
            if (foot.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 1.1 * em,
                child: Text(
                  foot,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: EncoreText.sans(
                    size: 0.55 * em,
                    letterSpacing: 0.3 * 0.55 * em,
                    color: p.fg.withValues(alpha: 0.75),
                  ),
                ),
              ),
            // Spine shadow on the left edge.
            const Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 0.8 * em,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0x47000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditionContent extends StatelessWidget {
  const _EditionContent({required this.score, required this.palette});

  final Score score;
  final _Palette palette;

  static const double em = ScoreCover.em;

  @override
  Widget build(BuildContext context) {
    final fg = palette.fg;
    final henle = score.cover == CoverStyle.henle;
    final box = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 0.9 * em,
        horizontal: 0.6 * em,
      ),
      decoration: henle
          ? BoxDecoration(
              color: const Color(0xFFF6F2E7),
              borderRadius: BorderRadius.circular(0.2 * em),
              border: Border.all(color: const Color(0x261D3557)),
            )
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            score.composer.toUpperCase(),
            textAlign: TextAlign.center,
            style: EncoreText.sans(
              size: 0.68 * em,
              weight: FontWeight.w600,
              letterSpacing: 0.2 * 0.68 * em,
              color: fg,
            ),
          ),
          const SizedBox(height: 0.5 * em),
          Text(
            score.title,
            textAlign: TextAlign.center,
            style: EncoreText.serif(size: 1.45 * em, height: 1.12, color: fg),
          ),
          const SizedBox(height: 0.5 * em),
          Container(
            width: score.cover == CoverStyle.navy ? 4 * em : 2.4 * em,
            height: 1,
            color: fg.withValues(alpha: 0.55),
          ),
          const SizedBox(height: 0.5 * em),
          Text(
            score.subtitle,
            textAlign: TextAlign.center,
            style: EncoreText.serif(
              size: 0.7 * em,
              weight: FontWeight.w400,
              style: FontStyle.italic,
              color: fg.withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(1.1 * em),
      child: Center(child: box),
    );
  }
}
