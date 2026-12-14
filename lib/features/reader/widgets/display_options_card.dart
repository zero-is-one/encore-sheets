import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/motion.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../display_modes.dart';
import '../reader_models.dart';
import 'display_mode_line.dart';
import 'display_options_body.dart';
import 'display_panel_parts.dart';

/// The Display options card. At the top, the display mode in use and why
/// ([DisplayModeLine], which pins another); below it the mode's view, fit
/// and turns, which every score shares while that mode is in use. Paper is
/// in Settings › Display, for every mode.
class DisplayOptionsCard extends StatelessWidget {
  const DisplayOptionsCard({
    required this.options,
    required this.inSetlist,
    required this.runsOn,
    required this.onChanged,
    required this.onClose,
    this.onEditModes,
    super.key,
  });

  /// The options the reader uses ([DisplayModes.live]): edits go to the
  /// mode in use.
  final DisplayOptions options;

  /// The reader is playing a setlist.
  final bool inSetlist;

  /// Pages run on past the screen (Scroll, or a page drawn wider than the
  /// screen is tall), so half-page turns stop at split lines.
  final bool runsOn;

  final VoidCallback onChanged;
  final VoidCallback onClose;

  /// Opens Settings › Display › Display modes, from the end of the mode
  /// menu; null in a score window.
  final VoidCallback? onEditModes;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onClose,
            child: const ColoredBox(color: EncoreColors.scrimLight),
          ),
        ),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, c) => Center(child: _card(context, c)),
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, BoxConstraints c) {
    return FrostedPanel(
      width: math.min(460.0, c.maxWidth - 32),
      radius: 24,
      padding: const EdgeInsets.all(20),
      borderColor: DisplayModes.pinned != null
          ? EncoreColors.amber.withValues(alpha: 0.75)
          : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: math.max(200, c.maxHeight - 32)),
        child: SingleChildScrollView(
          child: AnimatedSize(
            duration: motion(context, const Duration(milliseconds: 200)),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DisplayPanelHeader(
                  title: context.l10n.displayTitle,
                  onClose: onClose,
                ),
                const SizedBox(height: 16),
                DisplayModeLine(
                  inSetlist: inSetlist,
                  onPicked: onChanged,
                  onEdit: onEditModes,
                ),
                const SizedBox(height: 18),
                DisplayOptionsBody(
                  options: options,
                  runsOn: runsOn,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
