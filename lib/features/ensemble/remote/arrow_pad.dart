import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../ensemble_protocol.dart';

/// The remote's four arrows: left and right turn pages; up and down turn
/// half a page on devices held upright with half-page turns on, and move
/// to the page's top or bottom on the others.
class ArrowPad extends StatelessWidget {
  const ArrowPad({required this.onCommand, super.key});

  final void Function(RemoteCommand c) onCommand;

  static const _size = 84.0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget arrow(
      IconData icon,
      RemoteCommand c,
      String tip, {
      bool big = false,
    }) => Tooltip(
      message: tip,
      child: SizedBox.square(
        dimension: big ? _size * 1.15 : _size,
        child: Material(
          color: big
              ? EncoreColors.amber.withValues(alpha: 0.18)
              : EncoreColors.white(0.07),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => onCommand(c),
            child: Icon(
              icon,
              size: big ? 40 : 32,
              color: big ? EncoreColors.amber : Colors.white,
            ),
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        arrow(TablerIcons.chevron_up, RemoteCommand.up, l10n.ensembleRemoteUp),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            arrow(
              TablerIcons.chevron_left,
              RemoteCommand.previous,
              l10n.ensembleRemotePrevious,
              big: true,
            ),
            const SizedBox(width: _size * 0.6),
            arrow(
              TablerIcons.chevron_right,
              RemoteCommand.next,
              l10n.ensembleRemoteNext,
              big: true,
            ),
          ],
        ),
        arrow(
          TablerIcons.chevron_down,
          RemoteCommand.down,
          l10n.ensembleRemoteDown,
        ),
      ],
    );
  }
}
