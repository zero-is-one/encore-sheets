import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../backup/widgets/backup_list_row.dart';
import '../backup/widgets/inline_confirm.dart';
import '../reader/widgets/reader_dialogs.dart';
import 'trash.dart';

/// Tools › Trash: what the Trash is, then the deleted scores with
/// Recover, and Empty Trash (which asks first). UI only: nothing is
/// erased from disk.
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
    final muted = EncoreText.sans(size: 13, color: EncoreColors.white(0.6));
    return ListenableBuilder(
      listenable: _trash,
      builder: (context, _) => ReaderDialog(
        eyebrow: 'LIBRARY',
        title: 'Trash',
        width: 480,
        onClose: widget.onClose,
        children: [
          const SizedBox(height: 12),
          Text(
            'When you delete a score it comes here instead of being erased. '
            "It stays for ${Trash.keepDays} days, then it's deleted for "
            'good. Recover puts it back with its markings, bookmarks and '
            'setlist places.',
            style: muted.copyWith(height: 1.45),
          ),
          const SizedBox(height: 16),
          if (_confirmEmpty)
            InlineConfirm(
              message:
                  'Delete ${_trash.items.length} scores for good? This '
                  "can't be undone.",
              confirmLabel: 'Empty Trash',
              destructive: true,
              onCancel: () => setState(() => _confirmEmpty = false),
              onConfirm: () {
                _trash.empty();
                setState(() => _confirmEmpty = false);
                widget.onToast?.call('Trash emptied');
              },
            ),
          Container(
            margin: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              color: EncoreColors.white(0.05),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                for (final (i, t) in _trash.items.indexed) ...[
                  if (i > 0)
                    Divider(height: 1, color: EncoreColors.white(0.06)),
                  BackupListRow(
                    icon: TablerIcons.file_music,
                    title: t.score.title,
                    subtitle:
                        '${t.score.composer} · ${_when(t.daysAgo)} · '
                        '${Trash.keepDays - t.daysAgo} days left',
                    action: 'Recover',
                    onAction: () {
                      _trash.recover(t.score);
                      widget.onToast?.call('Recovered ${t.score.title}');
                    },
                  ),
                ],
                if (_trash.items.isEmpty)
                  SizedBox(
                    height: 64,
                    child: Center(child: Text('Trash is empty', style: muted)),
                  ),
              ],
            ),
          ),
          if (_trash.items.isNotEmpty && !_confirmEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() => _confirmEmpty = true),
                child: Text(
                  'Empty Trash',
                  style: EncoreText.sans(size: 13, color: EncoreColors.rose),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _when(int days) => switch (days) {
    0 => 'deleted today',
    1 => 'deleted yesterday',
    _ => 'deleted $days days ago',
  };
}
