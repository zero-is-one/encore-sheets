import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'eraser_parts.dart';
import 'option_parts.dart';
import 'tool_settings.dart';

/// The Eraser's options: a row for each way of erasing (drag across, with
/// its sizes, draw a box or tap), and Clear page set apart below. They stay
/// open while choosing; erasing on the page closes them.
class EraserOptions extends StatelessWidget {
  const EraserOptions({
    required this.settings,
    required this.onClearPage,
    super.key,
  });

  final ToolSettings settings;

  /// Null while the page has no ink: Clear page is gray.
  final VoidCallback? onClearPage;

  @override
  Widget build(BuildContext context) {
    final t = settings;
    return OptionsPanel(
      children: [
        const SizedBox(height: 4),
        for (final m in EraseMode.values)
          EraseModeRow(
            mode: m,
            on: m == t.erase,
            onTap: () => t.set(() => t.erase = m),
            // Only dragging across has a size.
            below: m == EraseMode.drag
                ? EraserSizeDots(
                    selected: t.eraserSize,
                    onSelect: (s) => t.set(() => t.eraserSize = s),
                  )
                : null,
          ),
        Container(
          width: 276,
          height: 1,
          margin: const EdgeInsets.symmetric(vertical: 8),
          color: EncoreColors.fillActive,
        ),
        _ClearPage(label: context.l10n.annotationClearPage, onTap: onClearPage),
      ],
    );
  }
}

/// Clear page: a rose row; gray and inert with no [onTap] (an empty page).
class _ClearPage extends StatelessWidget {
  const _ClearPage({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final fg = on ? EncoreColors.rose : EncoreColors.disabledText;
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      child: SizedBox(
        width: 276,
        height: 44,
        child: Tap(
          onTap: onTap,
          radius: 10,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: AppIcon(TablerIcons.trash, size: 18, color: fg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      weight: FontWeight.w600,
                      color: fg,
                    ),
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
