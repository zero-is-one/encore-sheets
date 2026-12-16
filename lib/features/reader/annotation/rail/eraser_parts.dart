import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'eraser_glyph.dart';
import 'tool_settings.dart';

/// One way of erasing: the icon the rail shows for it, its name and what it
/// does. The chosen one is lit amber, with its settings [below].
class EraseModeRow extends StatelessWidget {
  const EraseModeRow({
    required this.mode,
    required this.on,
    required this.onTap,
    this.below,
    super.key,
  });

  final EraseMode mode;
  final bool on;
  final VoidCallback onTap;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fg = on ? EncoreColors.amber : Colors.white;
    return Container(
      width: 276,
      decoration: BoxDecoration(
        color: on ? EncoreColors.amber.withValues(alpha: 0.14) : null,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            selected: on,
            button: true,
            label: mode.label(l10n),
            hint: mode.hint(l10n),
            excludeSemantics: true,
            child: Tap(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    EraserGlyph(mode: mode, color: fg, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mode.label(l10n),
                            style: EncoreText.sans(
                              size: TextSize.callout,
                              weight: FontWeight.w600,
                              color: fg,
                            ),
                          ),
                          Text(
                            mode.hint(l10n),
                            style: EncoreText.sans(
                              size: TextSize.footnote,
                              color: EncoreColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (on)
            if (below case final below?)
              Padding(
                // In line with the name.
                padding: const EdgeInsetsDirectional.fromSTEB(46, 2, 10, 12),
                child: below,
              ),
        ],
      ),
    );
  }
}

/// The eraser's sizes as dots that grow; [selected] is ringed amber.
class EraserSizeDots extends StatelessWidget {
  const EraserSizeDots({
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final EraserSize selected;
  final ValueChanged<EraserSize> onSelect;

  static const _dots = [8.0, 14.0, 22.0, 30.0];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        for (final (i, s) in EraserSize.values.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Semantics(
            selected: s == selected,
            button: true,
            label: s.label(l10n),
            excludeSemantics: true,
            child: Tooltip(
              message: s.label(l10n),
              child: SizedBox.square(
                dimension: 44,
                child: Tap(
                  onTap: () => onSelect(s),
                  radius: 22,
                  color: s == selected
                      ? EncoreColors.amber.withValues(alpha: 0.12)
                      : EncoreColors.fillRaised,
                  border: s == selected
                      ? Border.all(color: EncoreColors.amber, width: 2)
                      : null,
                  child: Center(
                    child: Container(
                      width: _dots[i],
                      height: _dots[i],
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
