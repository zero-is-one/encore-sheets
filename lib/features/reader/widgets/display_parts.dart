import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';

/// Paper tones as labelled swatches; the chosen one is ringed in amber.
class PaperPicker extends StatelessWidget {
  const PaperPicker({required this.paper, required this.onPaper, super.key});

  final Paper paper;
  final ValueChanged<Paper> onPaper;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      spacing: 10,
      children: [for (final p in Paper.values) _swatch(l10n, p)],
    );
  }

  Widget _swatch(AppLocalizations l10n, Paper p) {
    final name = switch (p) {
      Paper.white => l10n.displayPaperWhite,
      Paper.sepia => l10n.displayPaperSepia,
      Paper.night => l10n.displayPaperNight,
    };
    final on = p == paper;
    return Semantics(
      button: true,
      selected: on,
      label: l10n.displayPaperSwatch(p.name),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => onPaper(p),
        behavior: HitTestBehavior.opaque,
        child: Column(
          spacing: 6,
          children: [
            Tap(
              onTap: () => onPaper(p),
              radius: 10,
              border: Border.all(
                color: on ? EncoreColors.amber : EncoreColors.border,
                width: 2,
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Container(
                  width: 44,
                  height: 30,
                  decoration: BoxDecoration(
                    color: p.color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Center(
                    child: Text(
                      '♩',
                      style: EncoreText.serif(
                        size: TextSize.subhead,
                        color: p == Paper.night
                            ? const Color(0xFFE5E5E5)
                            : const Color(0xFF262626),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Text(
              name,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: on ? EncoreColors.amber : EncoreColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
