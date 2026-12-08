import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'eraser_parts.dart';
import 'option_parts.dart';
import 'tool_settings.dart';

/// The Eraser's options: picture tiles for drag across, draw a box or
/// tap, its size, and Clear page set apart below.
class EraserOptions extends StatelessWidget {
  const EraserOptions({
    required this.settings,
    required this.onClearPage,
    required this.onPicked,
    super.key,
  });

  final ToolSettings settings;

  final VoidCallback onClearPage;

  /// A mode was picked: the panel closes for erasing.
  final VoidCallback onPicked;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = settings;
    return OptionsPanel(
      children: [
        OptionLabel(l10n.annotationEraseModes),
        SizedBox(
          width: 276,
          child: EraseModeTiles(
            selected: t.erase,
            onSelect: (m) {
              t.set(() => t.erase = m);
              onPicked();
            },
          ),
        ),
        OptionHint(switch (t.erase) {
          EraseMode.drag => l10n.annotationEraseDragHint,
          EraseMode.box => l10n.annotationEraseBoxHint,
          EraseMode.tap => l10n.annotationEraseTapHint,
        }),
        if (t.erase == EraseMode.drag) ...[
          const SizedBox(height: 4),
          OptionLabel(l10n.annotationEraserSize),
          EraserSizeDots(
            selected: t.eraserSize,
            onSelect: (s) => t.set(() => t.eraserSize = s),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 10),
          child: SizedBox(
            width: 276,
            height: 1,
            child: ColoredBox(color: EncoreColors.white(0.1)),
          ),
        ),
        _ClearPage(label: l10n.annotationClearPage, onTap: onClearPage),
        const SizedBox(height: 6),
        SizedBox(
          width: 276,
          child: Text(
            l10n.annotationClearPageUndo,
            textAlign: TextAlign.center,
            style: EncoreText.sans(size: 11.5, color: EncoreColors.white(0.6)),
          ),
        ),
      ],
    );
  }
}

/// Clear page: a full-width rose outline button.
class _ClearPage extends StatelessWidget {
  const _ClearPage({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: SizedBox(
      width: 276,
      height: 40,
      child: Tap(
        onTap: onTap,
        radius: 10,
        border: Border.all(color: EncoreColors.rose.withValues(alpha: 0.6)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const AppIcon(
              TablerIcons.trash,
              size: 16,
              color: EncoreColors.rose,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: EncoreText.sans(
                size: 13,
                weight: FontWeight.w600,
                color: EncoreColors.rose,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
