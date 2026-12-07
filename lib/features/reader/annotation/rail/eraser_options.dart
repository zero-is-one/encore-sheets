import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../toolbar_parts.dart';
import 'option_parts.dart';
import 'tool_settings.dart';

/// The Eraser's options: drag across, draw a box or tap, and Clear page.
class EraserOptions extends StatelessWidget {
  const EraserOptions({
    required this.settings,
    required this.onClearPage,
    super.key,
  });

  final ToolSettings settings;

  final VoidCallback onClearPage;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = settings;
    return OptionsPanel(
      children: [
        OptionChoices(
          labels: [for (final m in EraseMode.values) m.label(l10n)],
          selected: t.erase.index,
          onSelect: (i) => t.set(() => t.erase = EraseMode.values[i]),
        ),
        OptionHint(switch (t.erase) {
          EraseMode.drag => l10n.annotationEraseDragHint,
          EraseMode.box => l10n.annotationEraseBoxHint,
          EraseMode.tap => l10n.annotationEraseTapHint,
        }),
        const SizedBox(height: 10),
        ToolbarPill(label: l10n.annotationClearPage, onTap: onClearPage),
      ],
    );
  }
}
