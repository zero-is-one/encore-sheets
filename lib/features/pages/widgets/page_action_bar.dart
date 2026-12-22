import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Floating bar shown while pages are selected: "N selected" and what can
/// be done with them. Short of room, Delete drops its label first, then
/// every action but Extract does; narrower still, the bar scrolls sideways.
class PageActionBar extends StatelessWidget {
  const PageActionBar({
    required this.count,
    required this.onRotateLeft,
    required this.onRotateRight,
    required this.onDuplicate,
    required this.onDelete,
    required this.onExtract,
    required this.onClear,
    super.key,
  });

  final int count;
  final VoidCallback onRotateLeft;
  final VoidCallback onRotateRight;
  final VoidCallback onDuplicate;

  /// Null when every page is selected: one has to stay.
  final VoidCallback? onDelete;
  final VoidCallback onExtract;
  final VoidCallback onClear;

  static const _padding = 8.0;
  static const _gap = 6.0;
  static const _countPadding = 10.0;
  static const _buttonHeight = 40.0;
  static const _buttonPadding = 12.0;
  static const _fontSize = 12.5;

  /// How wide [SoftButton] draws its icon at [_fontSize] (see [AppIcon]);
  /// [AmberButton]'s is a hair smaller.
  static const _iconWidth = (_fontSize - 0.5) * 1.2;

  static TextStyle get _countStyle => EncoreText.sans(
    size: TextSize.callout,
    weight: FontWeight.w600,
    color: EncoreColors.amber,
  );

  /// [text]'s width as a [Text] here would draw it.
  static double _textWidth(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// Width of a button with an icon and [label], as [SoftButton] and
  /// [AmberButton] lay it out: padding, icon, gap, text, padding.
  static double _labeledWidth(
    BuildContext context,
    String label,
    FontWeight weight,
  ) {
    final style = EncoreText.sans(size: _fontSize, weight: weight);
    return 2 * _buttonPadding +
        _iconWidth +
        8 +
        _textWidth(context, label, style);
  }

  Widget _action(
    IconData icon,
    String label,
    VoidCallback? onTap, {
    required bool iconOnly,
  }) => SoftButton(
    icon: icon,
    label: iconOnly ? null : label,
    tooltip: iconOnly ? label : null,
    onTap: onTap,
    height: _buttonHeight,
    radius: 12,
    fontSize: _fontSize,
    // Icon-only, the button is a square.
    horizontal: iconOnly ? (_buttonHeight - _iconWidth) / 2 : _buttonPadding,
    bordered: false,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final countLabel = l10n.pagesSelectedCount(count);
    double labeled(String label) =>
        _labeledWidth(context, label, FontWeight.w500);

    // Everything that never changes: panel edges, count, Extract, the round
    // close button and the gaps. A spare pixel absorbs rounding.
    final fixed =
        2 * (_padding + 1) +
        2 * _countPadding +
        _textWidth(context, countLabel, _countStyle) +
        _labeledWidth(context, l10n.pagesExtractToNewScore, FontWeight.w600) +
        _buttonHeight +
        6 * _gap +
        1;
    final others =
        labeled(l10n.pagesRotateLeft) +
        labeled(l10n.pagesRotateRight) +
        labeled(l10n.commonDuplicate);
    final allLabeled = fixed + others + labeled(l10n.commonDelete);
    final deleteAsIcon = fixed + others + _buttonHeight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final deleteIcon = constraints.maxWidth < allLabeled;
        final othersIcon = constraints.maxWidth < deleteAsIcon;
        return FrostedPanel(
          radius: 20,
          padding: const EdgeInsets.all(_padding),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: _gap,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: _countPadding,
                  ),
                  child: Text(countLabel, style: _countStyle),
                ),
                _action(
                  TablerIcons.rotate,
                  l10n.pagesRotateLeft,
                  onRotateLeft,
                  iconOnly: othersIcon,
                ),
                _action(
                  TablerIcons.rotate_clockwise,
                  l10n.pagesRotateRight,
                  onRotateRight,
                  iconOnly: othersIcon,
                ),
                _action(
                  TablerIcons.copy,
                  l10n.commonDuplicate,
                  onDuplicate,
                  iconOnly: othersIcon,
                ),
                _action(
                  TablerIcons.trash,
                  l10n.commonDelete,
                  onDelete,
                  iconOnly: deleteIcon,
                ),
                AmberButton(
                  icon: TablerIcons.file_export,
                  label: l10n.pagesExtractToNewScore,
                  onTap: onExtract,
                  height: _buttonHeight,
                  radius: 12,
                  fontSize: _fontSize,
                  horizontal: _buttonPadding,
                ),
                RoundIconButton(
                  icon: TablerIcons.x,
                  tooltip: l10n.pagesClearSelection,
                  onTap: onClear,
                  size: _buttonHeight,
                  iconSize: 14,
                  background: EncoreColors.fillRaised,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
