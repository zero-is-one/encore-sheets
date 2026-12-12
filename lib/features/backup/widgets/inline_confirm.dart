import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A question with Cancel and a confirm button, shown in place of a row
/// ("Restore this snapshot?", "Empty Recently deleted?").
class InlineConfirm extends StatelessWidget {
  const InlineConfirm({
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    required this.onCancel,
    this.destructive = false,
    super.key,
  });

  final String message;
  final String confirmLabel;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final accent = destructive ? EncoreColors.rose : EncoreColors.amber;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        spacing: 8,
        children: [
          Text(message, style: EncoreText.sans(size: TextSize.callout)),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              SoftButton(
                label: context.l10n.commonCancel,
                height: 32,
                radius: 9,
                fontSize: 12.5,
                horizontal: 12,
                onTap: onCancel,
              ),
              SizedBox(
                height: 32,
                child: Tap(
                  onTap: onConfirm,
                  radius: 9,
                  color: accent,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Center(
                      child: Text(
                        confirmLabel,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          weight: FontWeight.w600,
                          color: EncoreColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
