import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../share/widgets/text_segmented.dart';

/// Last backup line, the Full / Metadata only choice and the Create backup
/// button, which turns into a progress bar while [progress] is set.
class CreateBackupPanel extends StatelessWidget {
  const CreateBackupPanel({
    required this.lastBackup,
    required this.kind,
    required this.onKind,
    required this.progress,
    required this.onCreate,
    this.sizes = ('', ''),
    super.key,
  });

  /// About how big a Full and a Metadata only backup would be.
  final (String, String) sizes;

  final String lastBackup;
  final int kind;
  final ValueChanged<int> onKind;

  /// 0–1 while a backup runs, else null.
  final double? progress;
  final VoidCallback onCreate;

  static const kinds = ['Full', 'Metadata only'];

  @override
  Widget build(BuildContext context) {
    final muted = EncoreText.sans(size: 12, color: EncoreColors.white(0.5));
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.05),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppIcon(
                TablerIcons.cloud_check,
                size: 15,
                color: EncoreColors.emerald,
              ),
              const SizedBox(width: 10),
              Text('Last backup', style: muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  lastBackup,
                  key: const ValueKey('last-backup'),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(size: 13, weight: FontWeight.w500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextSegmented(
            options: kinds,
            selected: kind,
            onSelect: progress == null ? onKind : (_) {},
          ),
          const SizedBox(height: 6),
          Text(
            kind == 0
                ? 'Scores, markings, setlists and settings (about ${sizes.$1})'
                : 'Titles, tags, setlists and markings, no PDFs '
                      '(about ${sizes.$2})',
            style: muted,
          ),
          const SizedBox(height: 14),
          if (progress case final p?)
            _Progress(value: p)
          else
            AmberButton(
              label: 'Create backup',
              icon: TablerIcons.archive,
              height: 44,
              radius: 12,
              fontSize: 14,
              expand: true,
              onTap: onCreate,
            ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Creating backup…',
                  style: EncoreText.sans(size: 13),
                ),
              ),
              Text(
                '${(value * 100).round()}%',
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 6,
              backgroundColor: EncoreColors.white(0.1),
              color: EncoreColors.amber,
            ),
          ),
        ],
      ),
    );
  }
}
