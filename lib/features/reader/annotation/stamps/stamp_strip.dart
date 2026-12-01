import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../toolbar_parts.dart';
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

/// The Stamps tool's palette folded down to one row: favourite and recent
/// stamps, and a button that opens the whole palette. It leaves more of
/// the page in view while stamping.
class StampStrip extends StatelessWidget {
  const StampStrip({required this.session, required this.onExpand, super.key});

  final AnnotationSession session;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final s = session;
    return FrostedPanel(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 4,
                  children: [
                    for (final id in stripStamps(s.stamp, StampPrefs.shared))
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
            ToolbarButton(
              icon: TablerIcons.chevron_down,
              tooltip: context.l10n.annotationStampShowAll,
              onTap: onExpand,
            ),
          ],
        ),
      ),
    );
  }
}
