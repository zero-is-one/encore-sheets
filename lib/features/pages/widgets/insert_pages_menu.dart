import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// "Insert pages" popover: from another score in the library, or from a
/// file ([onFile] picks one).
class InsertPagesMenu extends StatefulWidget {
  const InsertPagesMenu({
    required this.currentScoreId,
    required this.onScore,
    required this.onFile,
    super.key,
  });

  final int currentScoreId;
  final ValueChanged<Score> onScore;
  final VoidCallback onFile;

  @override
  State<InsertPagesMenu> createState() => _InsertPagesMenuState();
}

class _InsertPagesMenuState extends State<InsertPagesMenu> {
  var _scores = false;

  @override
  Widget build(BuildContext context) {
    final others = [
      for (final s in Library.shared.scores)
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
                  'From another score',
                  () => setState(() => _scores = false),
                  bold: true,
                ),
                ConstrainedBox(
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
                          trailing: '${s.pages} pp',
                        ),
                    ],
                  ),
                ),
              ]
            : [
                _row(
                  TablerIcons.files,
                  'From another score…',
                  () => setState(() => _scores = true),
                  chevron: true,
                ),
                _row(TablerIcons.file_import, 'From a file…', widget.onFile),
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
  }) => SizedBox(
    height: 44,
    child: Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            AppIcon(icon, size: 15, color: EncoreColors.white(0.7)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: 13.5,
                  weight: bold ? FontWeight.w600 : FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
            if (trailing != null)
              Text(
                trailing,
                style: EncoreText.sans(
                  size: 11.5,
                  color: EncoreColors.white(0.4),
                ),
              ),
            if (chevron)
              AppIcon(
                TablerIcons.chevron_right,
                size: 13,
                color: EncoreColors.white(0.4),
              ),
          ],
        ),
      ),
    ),
  );
}
