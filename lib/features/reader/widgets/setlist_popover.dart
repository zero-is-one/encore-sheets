import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../open_reader.dart';
import 'setlist_current_card.dart';

/// The reader's one dropdown while reading a setlist (from its title or
/// the amber setlist label): the running order, with the open piece
/// expanded into a card with its details and an info button ([onInfo]),
/// plus previous/next controls. Tapping another row opens that piece.
class SetlistPopover extends StatelessWidget {
  const SetlistPopover({
    required this.setlist,
    required this.current,
    required this.onInfo,
    super.key,
  });

  final Setlist setlist;

  /// The score open in the reader.
  final Score current;

  /// Opens the score details.
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final l = setlist;
    final index = setlistIndex(l, current);
    void go(int i) {
      if (i >= 0 && i < l.scoreIds.length && i != index) {
        replaceReader(context, l.scores[i], setlist: l);
      }
    }

    return FrostedPanel(
      width: 340,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Row(
              children: [
                const Fa(
                  FontAwesomeIcons.listOl,
                  size: 11,
                  color: EncoreColors.amber,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l.name.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.label(color: EncoreColors.amber),
                  ),
                ),
                Text(
                  '${index + 1} of ${l.scoreIds.length}',
                  style: EncoreText.sans(
                    size: 11,
                    color: EncoreColors.white(0.45),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < l.scores.length; i++)
            if (i == index)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: SetlistCurrentCard(
                  score: current,
                  number: i + 1,
                  onInfo: onInfo,
                ),
              )
            else
              Tap(onTap: () => go(i), radius: 12, child: _row(l, i, index)),
          const SizedBox(height: 8),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: SoftButton(
                  icon: FontAwesomeIcons.backwardStep,
                  label: 'Previous',
                  height: 40,
                  radius: 12,
                  fontSize: 13,
                  bordered: false,
                  onTap: () => go(index - 1),
                ),
              ),
              Expanded(
                child: AmberButton(
                  label: 'Next score  ⏭',
                  height: 40,
                  radius: 12,
                  fontSize: 13,
                  expand: true,
                  onTap: () => go(index + 1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// A piece other than the open one: dimmed with a check once played.
  Widget _row(Setlist l, int i, int index) {
    final done = i < index;
    final color = done ? EncoreColors.white(0.55) : Colors.white;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              '${i + 1}',
              textAlign: TextAlign.center,
              style: EncoreText.sans(size: 11, color: EncoreColors.white(0.45)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l.scores[i].title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: 13, color: color),
            ),
          ),
          if (done) Fa(FontAwesomeIcons.check, size: 11, color: color),
        ],
      ),
    );
  }
}
