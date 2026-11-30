import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/widgets/library_menus.dart';
import '../open_reader.dart';
import 'setlist_current_card.dart';

/// Opened from the reader's title when the score isn't read from a setlist:
/// the score's details, "Add to setlist…", and the setlists it's already in
/// (tapping one reads the score from that setlist).
class ScoreInfoPopover extends StatefulWidget {
  const ScoreInfoPopover({
    required this.score,
    required this.onDismiss,
    required this.onInfo,
    super.key,
  });

  final Score score;
  final VoidCallback onDismiss;

  /// Opens the score details.
  final VoidCallback onInfo;

  @override
  State<ScoreInfoPopover> createState() => _ScoreInfoPopoverState();
}

class _ScoreInfoPopoverState extends State<ScoreInfoPopover> {
  /// Showing the "add to setlist" checklist instead of the details.
  bool _adding = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.score;
    if (_adding) {
      return AddToSetlistMenu(scoreIds: [s.id], onDone: widget.onDismiss);
    }
    final setlists = [
      for (final l in sampleSetlists)
        if (l.scoreIds.contains(s.id)) l,
    ];
    final muted = EncoreText.sans(size: 12, color: EncoreColors.white(0.5));
    return FrostedPanel(
      width: 320,
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.title, style: EncoreText.serif(size: 18)),
                    const SizedBox(height: 2),
                    Text('${s.composer} · ${s.subtitle}', style: muted),
                    Text(
                      '${s.pages} pages · ~${s.minutes} min · opened '
                      '${s.lastOpened.toLowerCase()}',
                      style: muted,
                    ),
                  ],
                ),
              ),
              InfoButton(onTap: widget.onInfo),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in [s.era, ...s.tags])
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: EncoreColors.white(0.07),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    t,
                    style: EncoreText.sans(
                      size: 11.5,
                      color: EncoreColors.white(0.75),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: EncoreColors.white(0.08)),
          const SizedBox(height: 6),
          _row(
            FontAwesomeIcons.plus,
            'Add to setlist…',
            null,
            () => setState(() => _adding = true),
          ),
          if (setlists.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
              child: Text(
                'IN ${setlists.length} SETLIST${setlists.length == 1 ? '' : 'S'}',
                style: EncoreText.label(color: EncoreColors.white(0.45)),
              ),
            ),
            for (final l in setlists)
              _row(
                FontAwesomeIcons.listOl,
                l.name,
                '${setlistIndex(l, s) + 1} of ${l.scoreIds.length}',
                () => replaceReader(context, s, setlist: l),
              ),
          ],
        ],
      ),
    );
  }

  Widget _row(
    FaIconData icon,
    String label,
    String? trailing,
    VoidCallback onTap,
  ) => SizedBox(
    height: 40,
    child: Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              child: Fa(icon, size: 12, color: EncoreColors.white(0.7)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(size: 13.5),
              ),
            ),
            if (trailing != null)
              Text(
                trailing,
                style: EncoreText.sans(
                  size: 11,
                  color: EncoreColors.white(0.4),
                ),
              ),
            const SizedBox(width: 8),
            Fa(
              FontAwesomeIcons.chevronRight,
              size: 10,
              color: EncoreColors.white(0.3),
            ),
          ],
        ),
      ),
    ),
  );
}
