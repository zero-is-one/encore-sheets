import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../toolbar_parts.dart';
import 'stamp_maker.dart';
import 'stamp_palette_rows.dart';
import 'stamp_tile.dart';
import 'stamps.dart';

/// Most stamps the folded palette shows.
const stripMax = 8;

/// The stamps the folded palette shows: the one picked (when it isn't
/// among them), then favourites, then recent ones, at most [stripMax].
List<String> stripStamps(String picked, StampPrefs prefs) {
  final quick = prefs.quick;
  return [
    if (!quick.contains(picked)) picked,
    ...quick,
  ].take(stripMax).toList();
}

/// The stamps panel folded down to one row under the toolbar: favourite
/// and recent stamps, the size (tap for the size, opacity and colour
/// rows), New stamp, and a button that opens the whole panel. It leaves
/// most of the page in view while stamping.
class StampStrip extends StatefulWidget {
  const StampStrip({required this.session, required this.onExpand, super.key});

  final AnnotationSession session;
  final VoidCallback onExpand;

  @override
  State<StampStrip> createState() => _StampStripState();
}

class _StampStripState extends State<StampStrip> {
  bool _settings = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final l10n = context.l10n;
    final prefs = StampPrefs.shared;
    return FrostedPanel(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 4,
                      children: [
                        for (final id in stripStamps(s.stamp, prefs))
                          if (stampById(id) case final def?)
                            StampTile(
                              stamp: def,
                              selected: s.stamp == id,
                              onTap: () => s.update(() => s.stamp = id),
                            ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Tooltip(
                  message: l10n.annotationStampSize,
                  child: Tap(
                    onTap: () => setState(() => _settings = !_settings),
                    radius: 10,
                    color: _settings
                        ? EncoreColors.amber.withValues(alpha: 0.18)
                        : Colors.transparent,
                    child: SizedBox(
                      width: 44,
                      height: 40,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 5,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: (prefs.color ?? s.pen.color).withValues(
                                alpha: prefs.opacity,
                              ),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: EncoreColors.white(0.5),
                              ),
                            ),
                          ),
                          Text(
                            '${prefs.size.round()}',
                            style: EncoreText.sans(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: EncoreColors.white(0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                ToolbarButton(
                  icon: TablerIcons.plus,
                  tooltip: l10n.annotationStampNew,
                  onTap: openStampMaker,
                ),
                ToolbarButton(
                  icon: TablerIcons.chevron_down,
                  tooltip: l10n.annotationStampShowAll,
                  onTap: widget.onExpand,
                ),
              ],
            ),
            if (_settings)
              SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 4),
                    const StampSizeRow(),
                    const StampOpacityRow(),
                    StampColorRow(penColor: s.pen.color),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
