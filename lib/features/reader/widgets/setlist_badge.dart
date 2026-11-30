import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../open_reader.dart';

/// Amber "≡ 2/5" badge that takes the toolbar Setlists button's place while
/// reading a setlist; tapping it opens that setlist.
class SetlistBadge extends StatelessWidget {
  const SetlistBadge({
    required this.setlist,
    required this.current,
    required this.active,
    required this.onTap,
    super.key,
  });

  final Setlist setlist;

  /// The score open in the reader.
  final Score current;

  /// A setlist popover is open.
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const amber = EncoreColors.amber;
    return SizedBox(
      height: 40,
      child: Center(
        child: Tap(
          onTap: onTap,
          radius: 10,
          color: amber.withValues(alpha: active ? 0.28 : 0.16),
          border: Border.all(color: amber.withValues(alpha: 0.6)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Fa(FontAwesomeIcons.listOl, size: 13, color: amber),
                const SizedBox(width: 7),
                Text(
                  '${setlistIndex(setlist, current) + 1}/'
                  '${setlist.scoreIds.length}',
                  style: EncoreText.sans(
                    size: 13,
                    weight: FontWeight.w600,
                    color: amber,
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
