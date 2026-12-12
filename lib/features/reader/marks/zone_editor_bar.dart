import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The zone editor's bottom bar: + (a new zone), ‹ page › , Reset (look
/// for this page's systems again) and Done. The grips at both ends drag it
/// up and down ([onLift] with how far), out of the way of the music.
class ZoneEditorBar extends StatelessWidget {
  const ZoneEditorBar({
    required this.page,
    required this.pageCount,
    required this.onPage,
    required this.onAdd,
    required this.onReset,
    required this.onDone,
    required this.onLift,
    this.resetting = false,
    super.key,
  });

  /// 0-based page shown, of [pageCount].
  final int page;
  final int pageCount;
  final ValueChanged<int> onPage;

  /// Null when the page has no room for another zone.
  final VoidCallback? onAdd;
  final VoidCallback onReset;
  final VoidCallback onDone;
  final ValueChanged<double> onLift;

  /// Reset is looking for the systems.
  final bool resetting;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: EncoreColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x59000000),
            blurRadius: 30,
            offset: Offset(0, 10),
          ),
        ],
      ),
      // Pages run left to right in every language.
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            _grip(l10n.reflowMoveBar),
            _icon(TablerIcons.plus, l10n.reflowAddZone, onAdd),
            _icon(
              TablerIcons.chevron_left,
              l10n.readerZonePrevious,
              page == 0 ? null : () => onPage(page - 1),
            ),
            SizedBox(
              width: 72,
              child: Text(
                l10n.reflowPageNumber(page + 1),
                textAlign: TextAlign.center,
                style: EncoreText.sans(size: TextSize.callout),
              ),
            ),
            _icon(
              TablerIcons.chevron_right,
              l10n.readerZoneNext,
              page >= pageCount - 1 ? null : () => onPage(page + 1),
            ),
            SoftButton(
              icon: TablerIcons.refresh,
              label: l10n.commonReset,
              height: 40,
              radius: 10,
              fontSize: 13,
              horizontal: 12,
              onTap: resetting ? null : onReset,
            ),
            AmberButton(
              label: l10n.commonDone,
              height: 40,
              radius: 10,
              fontSize: 13,
              onTap: onDone,
            ),
            _grip(l10n.reflowMoveBar),
          ],
        ),
      ),
    );
  }

  Widget _icon(IconData icon, String tooltip, VoidCallback? onTap) =>
      RoundIconButton(
        tooltip: tooltip,
        icon: icon,
        size: 40,
        iconSize: 16,
        background: EncoreColors.fillRaised,
        foreground: onTap == null ? EncoreColors.iconFaint : Colors.white,
        onTap: onTap,
      );

  Widget _grip(String tooltip) => Tooltip(
    message: tooltip,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragUpdate: (d) => onLift(-d.delta.dy),
      child: SizedBox(
        width: 32,
        height: 52,
        child: Center(
          child: AppIcon(
            TablerIcons.grip_vertical,
            size: 18,
            color: EncoreColors.textMuted,
          ),
        ),
      ),
    ),
  );
}
