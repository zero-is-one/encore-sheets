import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'library_popover_rows.dart';

/// Search + recent/scores/setlists switcher under the toolbar's search icon.
class LibraryPopover extends StatefulWidget {
  const LibraryPopover({super.key});

  @override
  State<LibraryPopover> createState() => _LibraryPopoverState();
}

class _LibraryPopoverState extends State<LibraryPopover> {
  String _tab = 'Recent';

  @override
  Widget build(BuildContext context) {
    final rows = switch (_tab) {
      'Scores' => [
        _group('ALL SCORES', '${sampleScores.length}'),
        for (final s in sampleScores.take(10)) LibraryScoreRow(score: s),
      ],
      'Setlists' => [
        _group('SETLISTS', '${sampleSetlists.length}'),
        for (final l in sampleSetlists) LibrarySetlistRow(setlist: l),
      ],
      _ => [
        _group('RECENTLY OPENED', null),
        for (final s in sampleScores.take(4)) LibraryScoreRow(score: s),
      ],
    };
    return FrostedPanel(
      width: 380,
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: EncoreColors.white(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Fa(
                  FontAwesomeIcons.magnifyingGlass,
                  size: 13,
                  color: EncoreColors.white(0.45),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Search scores, setlists, composers…',
                    style: EncoreText.sans(
                      size: 14,
                      color: EncoreColors.white(0.35),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in ['Chopin', 'Recital', 'Grade 3', 'Debussy'])
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: EncoreColors.white(0.08),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Fa(
                          FontAwesomeIcons.clockRotateLeft,
                          size: 9,
                          color: EncoreColors.white(0.4),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          t,
                          style: EncoreText.sans(
                            size: 11.5,
                            color: EncoreColors.white(0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: EncoreColors.white(0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              spacing: 4,
              children: [
                for (final t in ['Recent', 'Scores', 'Setlists'])
                  Expanded(
                    child: SizedBox(
                      height: 32,
                      child: Tap(
                        onTap: () => setState(() => _tab = t),
                        radius: 8,
                        color: _tab == t ? Colors.white : Colors.transparent,
                        child: Center(
                          child: Text(
                            t,
                            style: EncoreText.sans(
                              size: 12,
                              weight: FontWeight.w500,
                              color: _tab == t
                                  ? EncoreColors.ink
                                  : EncoreColors.white(0.65),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: rows,
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(String title, String? count) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: EncoreText.label(color: EncoreColors.white(0.45)),
          ),
        ),
        if (count != null)
          Text(
            count,
            style: EncoreText.sans(size: 10.5, color: EncoreColors.white(0.35)),
          ),
      ],
    ),
  );
}
