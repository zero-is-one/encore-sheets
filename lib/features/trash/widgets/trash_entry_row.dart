import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../backup/backup_actions.dart' show formatBytes;
import '../../backup/widgets/inline_confirm.dart';

/// A deleted score or setlist in the Trash: Recover brings it back, and
/// Delete erases just this one for good, asking first and saying how much
/// space that frees. On an upright phone Delete is in a ⋯ menu, and
/// [about] and [left] stand in for the longer [subtitle].
class TrashEntryRow extends StatefulWidget {
  const TrashEntryRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.about,
    required this.left,
    required this.onRecover,
    required this.onErase,
    this.bytes,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  /// What it is (the composer, or that it's a setlist; may be empty) and
  /// how long it stays.
  final String about;
  final String left;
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
    final upright = PhoneScreen.upright(context);
    return Padding(
      padding: upright
          ? const EdgeInsetsDirectional.fromSTEB(12, 8, 0, 8)
          : const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 8),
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
              SizedBox(width: upright ? 6 : 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: upright ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: TextSize.body),
                    ),
                    if (upright)
                      // The days left whole, on a second line if need be.
                      Wrap(
                        spacing: 4,
                        children: [
                          if (widget.about.isNotEmpty)
                            _small('${widget.about} ·'),
                          _small(widget.left),
                        ],
                      )
                    else
                      _small(widget.subtitle),
                  ],
                ),
              ),
              if (asking == null) ...[
                _action(
                  l10n.trashRecover,
                  EncoreColors.amber,
                  widget.onRecover,
                ),
                if (upright)
                  _more(l10n)
                else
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

  Widget _small(String text) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textMuted,
    ),
  );

  Widget _more(AppLocalizations l10n) => PopupMenuButton<VoidCallback>(
    tooltip: l10n.detailsFieldOptions(widget.title),
    color: EncoreColors.ink,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: EncoreColors.border),
    ),
    onSelected: (run) => run(),
    itemBuilder: (context) => [
      PopupMenuItem(
        height: 44,
        value: _ask,
        child: Row(
          spacing: 12,
          children: [
            const AppIcon(
              TablerIcons.trash,
              size: 16,
              color: EncoreColors.rose,
            ),
            Text(
              l10n.commonDelete,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.rose,
              ),
            ),
          ],
        ),
      ),
    ],
    child: SizedBox(
      width: 40,
      height: 40,
      child: Center(
        child: AppIcon(
          TablerIcons.dots,
          size: 16,
          color: EncoreColors.textTertiary,
        ),
      ),
    ),
  );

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
