import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../backup/widgets/backup_list_row.dart';
import '../backup/widgets/inline_confirm.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'trash.dart';

/// Tools › Trash: what the Trash is, then the deleted scores with
/// Recover, and Empty Trash (which asks first and erases their files).
class TrashCard extends StatefulWidget {
  const TrashCard({required this.onClose, this.onToast, super.key});

  final VoidCallback onClose;
  final ValueChanged<String>? onToast;

  @override
  State<TrashCard> createState() => _TrashCardState();
}

class _TrashCardState extends State<TrashCard> {
  final _trash = Trash.shared;
  bool _confirmEmpty = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = EncoreText.sans(
      size: TextSize.callout,
      color: EncoreColors.textTertiary,
    );
    return ListenableBuilder(
      listenable: _trash,
      builder: (context, _) => ReaderDialog(
        eyebrow: l10n.trashEyebrow,
        title: l10n.trashTitle,
        width: 480,
        onClose: widget.onClose,
        children: [
          const SizedBox(height: 12),
          Text(
            l10n.trashIntro(Trash.keepDays),
            style: muted.copyWith(height: 1.45),
          ),
          const SizedBox(height: 16),
          if (_confirmEmpty)
            InlineConfirm(
              message: l10n.trashEmptyConfirm(_trash.items.length),
              confirmLabel: l10n.trashEmpty,
              destructive: true,
              onCancel: () => setState(() => _confirmEmpty = false),
              onConfirm: () {
                _trash.empty();
                setState(() => _confirmEmpty = false);
                widget.onToast?.call(l10n.trashEmptied);
              },
            ),
          Container(
            margin: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              color: EncoreColors.fill,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (final (i, t) in _trash.items.indexed) ...[
                  if (i > 0) Divider(height: 1, color: EncoreColors.divider),
                  BackupListRow(
                    icon: TablerIcons.file_music,
                    title: t.score.title,
                    subtitle: l10n.trashItemSubtitle(
                      t.score.composer,
                      _when(l10n, t.daysAgo),
                      Trash.keepDays - t.daysAgo,
                    ),
                    action: l10n.trashRecover,
                    onAction: () {
                      _trash.recover(t.score);
                      widget.onToast?.call(l10n.trashRecovered(t.score.title));
                    },
                  ),
                ],
                if (_trash.items.isEmpty)
                  SizedBox(
                    height: 64,
                    child: Center(child: Text(l10n.trashIsEmpty, style: muted)),
                  ),
              ],
            ),
          ),
          if (_trash.items.isNotEmpty && !_confirmEmpty)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () => setState(() => _confirmEmpty = true),
                child: Text(
                  l10n.trashEmpty,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: EncoreColors.rose,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _when(AppLocalizations l10n, int days) => switch (days) {
    0 => l10n.trashDeletedToday,
    1 => l10n.trashDeletedYesterday,
    _ => l10n.trashDeletedDaysAgo(days),
  };
}
