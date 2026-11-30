import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../open_reader.dart';

/// The setlist the reader was opened from, with the open score highlighted
/// and previous/next score controls. Tapping a row opens that score.
class SetlistPopover extends StatelessWidget {
  const SetlistPopover({
    required this.setlist,
    required this.current,
    required this.onSwitch,
    super.key,
  });

  final Setlist setlist;

  /// "Switch setlist…": show all setlists instead.
  final VoidCallback onSwitch;

  /// The score open in the reader.
  final Score current;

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
      width: 320,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SETLIST',
                        style: EncoreText.label(
                          size: 11,
                          color: EncoreColors.white(0.45),
                        ),
                      ),
                      Text(
                        l.name,
                        style: EncoreText.sans(
                          size: 14,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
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
          const SizedBox(height: 6),
          SizedBox(
            height: 36,
            child: Tap(
              onTap: onSwitch,
              child: Center(
                child: Text(
                  'Switch setlist…',
                  style: EncoreText.sans(
                    size: 12,
                    color: EncoreColors.white(0.6),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Setlist l, int i, int index) {
    final done = i < index;
    final now = i == index;
    final color = now
        ? EncoreColors.amber
        : done
        ? EncoreColors.white(0.55)
        : Colors.white;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: now
            ? EncoreColors.amber.withValues(alpha: 0.15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              '${i + 1}',
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: 11,
                color: now ? color : EncoreColors.white(0.45),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l.scores[i].title,
              style: EncoreText.sans(
                size: 13,
                weight: now ? FontWeight.w500 : FontWeight.w400,
                color: color,
              ),
            ),
          ),
          if (done) Fa(FontAwesomeIcons.check, size: 11, color: color),
          if (now) Fa(FontAwesomeIcons.volumeHigh, size: 11, color: color),
        ],
      ),
    );
  }
}
