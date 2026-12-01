import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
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
                color: on ? EncoreColors.amber : EncoreColors.white(0.12),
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
                        size: 15,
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
                size: 12,
                color: on ? EncoreColors.amber : EncoreColors.white(0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Remember for this score" with a switch, at the foot of the Display
/// card: the pin lights amber when on. Off, the card's changes become the
/// default for every score without its own options.
class RememberRow extends StatelessWidget {
  const RememberRow({required this.on, required this.onTap, super.key});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DisplaySwitchRow(
      icon: on ? TablerIcons.pinned : TablerIcons.pin,
      title: l10n.displayRemember,
      hint: on ? l10n.displayRememberHint : l10n.displayRememberOffHint,
      on: on,
      onTap: onTap,
    );
  }
}

/// A row on the Display card: icon, title over a hint, and a switch. The
/// icon lights amber when [on].
class DisplaySwitchRow extends StatelessWidget {
  const DisplaySwitchRow({
    required this.icon,
    required this.title,
    required this.hint,
    required this.on,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String hint;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            AppIcon(
              icon,
              size: 16,
              color: on ? EncoreColors.amber : EncoreColors.white(0.5),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: EncoreText.sans(size: 14, weight: FontWeight.w500),
                  ),
                  Text(
                    hint,
                    style: EncoreText.sans(
                      size: 11.5,
                      color: EncoreColors.white(0.45),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            EncoreSwitch(value: on, onTap: onTap),
          ],
        ),
      ),
    );
  }
}
