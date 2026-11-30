import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Back, "Rearrange pages" over the score's title, "Insert pages" and Done.
/// 72 high like the Logbook's header.
class PageEditorHeader extends StatelessWidget {
  const PageEditorHeader({
    required this.scoreTitle,
    required this.pageCount,
    required this.insertOpen,
    required this.onBack,
    required this.onInsert,
    required this.onDone,
    super.key,
  });

  final String scoreTitle;
  final int pageCount;
  final bool insertOpen;
  final VoidCallback onBack;
  final VoidCallback onInsert;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: EncoreColors.ink,
        border: Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final compact = c.maxWidth < 560;
          return Row(
            children: [
              SizedBox.square(
                dimension: 44,
                child: Tap(
                  onTap: onBack,
                  radius: 8,
                  child: Center(
                    child: AppIcon(
                      TablerIcons.arrow_left,
                      size: 16,
                      color: EncoreColors.white(0.7),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rearrange pages',
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.serif(size: compact ? 18 : 22),
                    ),
                    Text(
                      '$scoreTitle · $pageCount pages',
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: 12,
                        color: EncoreColors.white(0.45),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SoftButton(
                icon: TablerIcons.file_plus,
                label: compact ? null : 'Insert pages',
                active: insertOpen,
                onTap: onInsert,
                height: 44,
                radius: 14,
                horizontal: compact ? 14 : 16,
              ),
              const SizedBox(width: 8),
              AmberButton(label: 'Done', onTap: onDone, height: 44, radius: 14),
            ],
          );
        },
      ),
    );
  }
}
