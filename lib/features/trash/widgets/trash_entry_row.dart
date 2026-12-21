import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../backup/backup_actions.dart' show formatBytes;
import '../../backup/widgets/inline_confirm.dart';

/// A deleted score or setlist in the Trash: Recover brings it back, and
/// Delete erases just this one for good, asking first and saying how much
/// space that frees.
class TrashEntryRow extends StatefulWidget {
  const TrashEntryRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onRecover,
    required this.onErase,
    this.bytes,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onRecover;
  final VoidCallback onErase;

  /// The space erasing it frees, measured when Delete asks; null when
  /// there's no file to measure (a setlist).
  final int? Function()? bytes;

  @override
  State<TrashEntryRow> createState() => _TrashEntryRowState();
}

class _TrashEntryRowState extends State<TrashEntryRow> {
  /// Delete is asking, with the space it frees ("" for none).
  String? _asking;

  void _ask() {
    final bytes = widget.bytes?.call();
    setState(
      () => _asking = bytes == null || bytes == 0
          ? ''
          : formatBytes(bytes, context.l10n.localeName),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final asking = _asking;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 22,
                child: AppIcon(
                  widget.icon,
                  size: 15,
                  color: EncoreColors.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: TextSize.body),
                    ),
                    Text(
                      widget.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (asking == null) ...[
                _action(
                  l10n.trashRecover,
                  EncoreColors.amber,
                  widget.onRecover,
                ),
                _action(l10n.commonDelete, EncoreColors.rose, _ask),
              ],
            ],
          ),
          if (asking != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: InlineConfirm(
                message: asking.isEmpty
                    ? l10n.trashEraseConfirm(widget.title)
                    : l10n.trashEraseConfirmFrees(widget.title, asking),
                confirmLabel: l10n.commonDelete,
                destructive: true,
                onCancel: () => setState(() => _asking = null),
                onConfirm: widget.onErase,
              ),
            ),
        ],
      ),
    );
  }

  Widget _action(String label, Color color, VoidCallback onTap) => Tap(
    onTap: onTap,
    radius: 9,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      child: Text(
        label,
        style: EncoreText.sans(
          size: TextSize.callout,
          weight: FontWeight.w500,
          color: color,
        ),
      ),
    ),
  );
}
