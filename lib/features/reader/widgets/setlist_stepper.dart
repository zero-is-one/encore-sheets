import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../open_reader.dart';

/// "‹ 2 / 5 ›" pill next to the reader's title while reading a setlist: the
/// arrows open the previous / next score, the middle opens the setlist
/// popover ([onOpenSetlist]).
class SetlistStepper extends StatelessWidget {
  const SetlistStepper({
    required this.setlist,
    required this.current,
    required this.open,
    required this.onOpenSetlist,
    super.key,
  });

  final Setlist setlist;

  /// The score open in the reader.
  final Score current;

  /// Whether the setlist popover is open (highlights the middle).
  final bool open;
  final VoidCallback onOpenSetlist;

  @override
  Widget build(BuildContext context) {
    final index = setlistIndex(setlist, current);
    final count = setlist.scoreIds.length;
    void go(int i) =>
        replaceReader(context, setlist.scores[i], setlist: setlist);

    return Container(
      height: 34,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.06),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: EncoreColors.white(0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _arrow(
            FontAwesomeIcons.chevronLeft,
            index > 0 ? () => go(index - 1) : null,
          ),
          Tap(
            onTap: onOpenSetlist,
            radius: 15,
            color: open ? EncoreColors.white(0.12) : Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(
                child: Text(
                  '${index + 1} / $count',
                  style: EncoreText.sans(
                    size: 12.5,
                    weight: FontWeight.w600,
                    color: EncoreColors.amber,
                  ),
                ),
              ),
            ),
          ),
          _arrow(
            FontAwesomeIcons.chevronRight,
            index < count - 1 ? () => go(index + 1) : null,
          ),
        ],
      ),
    );
  }

  /// Round arrow button; dimmed and inert at the setlist's ends.
  Widget _arrow(FaIconData icon, VoidCallback? onTap) => SizedBox.square(
    dimension: 30,
    child: Tap(
      onTap: onTap,
      radius: 15,
      child: Center(
        child: Fa(
          icon,
          size: 11,
          color: EncoreColors.white(onTap == null ? 0.2 : 0.8),
        ),
      ),
    ),
  );
}
