import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// "Insert pages" popover: from another score in the library, from a
/// file ([onFile] picks one), or blank ones ([onBlank] asks which).
class InsertPagesMenu extends StatefulWidget {
  const InsertPagesMenu({
    required this.currentScoreId,
    required this.onScore,
    required this.onFile,
    required this.onBlank,
    super.key,
  });

  final int currentScoreId;
  final ValueChanged<Score> onScore;
  final VoidCallback onFile;
  final VoidCallback onBlank;

  @override
  State<InsertPagesMenu> createState() => _InsertPagesMenuState();
}

class _InsertPagesMenuState extends State<InsertPagesMenu> {
  var _scores = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final others = [
      for (final s in Library.shared.visibleScores)
        if (s.id != widget.currentScoreId) s,
    ];
    return FrostedPanel(
      width: 280,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _scores
            ? [
                _row(
                  TablerIcons.chevron_left,
                  l10n.pagesInsertFromScoreTitle,
                  () => setState(() => _scores = false),
                  bold: true,
                  directionalIcon: true,
                ),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      children: [
                        for (final s in others)
                          _row(
                            TablerIcons.music,
                            s.title,
                            () => widget.onScore(s),
                            trailing: l10n.pagesScorePageCount(s.pages),
                          ),
                      ],
                    ),
                  ),
                ),
              ]
            : [
                _row(
                  TablerIcons.files,
                  l10n.pagesInsertFromScore,
                  () => setState(() => _scores = true),
                  chevron: true,
                ),
                _row(
                  TablerIcons.file_import,
                  l10n.pagesInsertFromFile,
                  widget.onFile,
                ),
                _row(
                  TablerIcons.file_description,
                  l10n.pagesInsertBlank,
                  widget.onBlank,
                ),
              ],
      ),
    );
  }

  Widget _row(
    IconData icon,
    String label,
    VoidCallback onTap, {
    String? trailing,
    bool chevron = false,
    bool bold = false,
    bool directionalIcon = false,
  }) => SizedBox(
    height: 44,
    child: Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            AppIcon(
              icon,
              size: 15,
              color: EncoreColors.textSecondary,
              directional: directionalIcon,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: bold ? FontWeight.w600 : FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
            if (trailing != null)
              Text(
                trailing,
                style: EncoreText.sans(
                  size: TextSize.caption,
                  color: EncoreColors.textMuted,
                ),
              ),
            if (chevron)
              AppIcon(
                TablerIcons.chevron_right,
                size: 13,
                color: EncoreColors.textMuted,
                directional: true,
              ),
          ],
        ),
      ),
    ),
  );
}
