import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'action_buttons_editor.dart';

/// The Links & Buttons panel folded into one bar while a tap on the page
/// places something, so the page stays clear: the step (a link's start,
/// then where it lands), what to tap, the pager and Cancel. The panel
/// comes back once the link or button is placed.
class PlacingBar extends StatelessWidget {
  const PlacingBar({
    required this.editor,
    required this.page,
    required this.pageCount,
    required this.onStep,
    super.key,
  });

  final ActionButtonsEditor editor;

  /// 0-based page showing, and how many pages the score has.
  final int page;
  final int pageCount;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final e = editor;
    final text = switch (e.placing) {
      Placing.linkStart => l10n.marksPlaceLinkStart,
      Placing.linkLanding => l10n.marksPlaceLinkLanding,
      Placing.button => l10n.marksPlaceButton(e.arming?.label(l10n) ?? ''),
      Placing.nothing => '',
    };
    final link = e.placing != Placing.button;
    return FrostedPanel(
      radius: 28,
      padding: const EdgeInsetsDirectional.fromSTEB(18, 6, 6, 6),
      borderColor: EncoreColors.amber.withValues(alpha: 0.55),
      child: Row(
        children: [
          if (link) ...[
            _dot(on: true),
            const SizedBox(width: 4),
            _dot(on: e.placing == Placing.linkLanding),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: 13.5, color: EncoreColors.amber),
            ),
          ),
          const SizedBox(width: 8),
          // Pages run left to right in every language: never mirrored.
          Directionality(
            textDirection: TextDirection.ltr,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RoundIconButton(
                  icon: TablerIcons.chevron_left,
                  size: 44,
                  iconSize: 14,
                  background: EncoreColors.white(0.08),
                  onTap: page > 0 ? () => onStep(-1) : null,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    l10n.readerPagerLabel(page + 1, pageCount),
                    style: EncoreText.sans(size: 12.5),
                  ),
                ),
                RoundIconButton(
                  icon: TablerIcons.chevron_right,
                  size: 44,
                  iconSize: 14,
                  background: EncoreColors.white(0.08),
                  onTap: page < pageCount - 1 ? () => onStep(1) : null,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SoftButton(
            label: l10n.commonCancel,
            height: 44,
            radius: 22,
            fontSize: 13,
            onTap: () => e.update(e.cancelPlacing),
          ),
        ],
      ),
    );
  }

  Widget _dot({required bool on}) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: on ? EncoreColors.amber : EncoreColors.white(0.25),
    ),
  );
}
