import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Back, "Rearrange pages" over the score's title, Undo, "Insert pages" and
/// Done.
/// 72 high like the Logbook's header.
class PageEditorHeader extends StatelessWidget {
  const PageEditorHeader({
    required this.scoreTitle,
    required this.pageCount,
    required this.insertOpen,
    required this.onBack,
    required this.onUndo,
    required this.onInsert,
    required this.onDone,
    super.key,
  });

  final String scoreTitle;
  final int pageCount;
  final bool insertOpen;
  final VoidCallback onBack;

  /// Takes back the last change; null (grayed out) when there is none.
  final VoidCallback? onUndo;
  final VoidCallback onInsert;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: EncoreColors.ink,
        border: Border(bottom: BorderSide(color: EncoreColors.divider)),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final compact = c.maxWidth < 560;
          final undoLabel = c.maxWidth >= 720;
          return Row(
            children: [
              SizedBox.square(
                dimension: 44,
                child: Tap(
                  onTap: onBack,
                  tooltip: l10n.commonBack,
                  radius: 8,
                  child: Center(
                    child: AppIcon(
                      TablerIcons.arrow_left,
                      size: 16,
                      color: EncoreColors.textSecondary,
                      directional: true,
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
                      l10n.pagesEditorTitle,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.serif(
                        size: compact ? TextSize.title : TextSize.headline,
                      ),
                    ),
                    Text(
                      l10n.pagesEditorSubtitle(scoreTitle, pageCount),
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SoftButton(
                icon: TablerIcons.arrow_back_up,
                label: undoLabel ? l10n.commonUndo : null,
                tooltip: undoLabel ? null : l10n.commonUndo,
                onTap: onUndo,
                height: 44,
                radius: 14,
                horizontal: undoLabel ? 16 : 14,
              ),
              const SizedBox(width: 8),
              SoftButton(
                icon: TablerIcons.file_plus,
                label: compact ? null : l10n.pagesInsertPages,
                tooltip: compact ? l10n.pagesInsertPages : null,
                active: insertOpen,
                onTap: onInsert,
                height: 44,
                radius: 14,
                horizontal: compact ? 14 : 16,
              ),
              const SizedBox(width: 8),
              AmberButton(
                label: l10n.commonDone,
                onTap: onDone,
                height: 44,
                radius: 14,
              ),
            ],
          );
        },
      ),
    );
  }
}
