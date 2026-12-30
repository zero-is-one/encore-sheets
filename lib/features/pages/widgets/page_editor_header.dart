import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Back, "Rearrange pages" over the score's title, Undo, "Insert pages" and
/// Done.
/// 72 high like the Logbook's header. On a phone held upright the title has
/// a line of its own and the buttons are under it.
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

  /// On a phone held upright: the title's line, then the buttons' with the
  /// space under them.
  static const _titleLine = 62.0, _buttonsLine = 56.0;

  static double heightIn(BuildContext context) =>
      PhoneScreen.upright(context) ? _titleLine + _buttonsLine : 72;

  final String scoreTitle;
  final int pageCount;
  final bool insertOpen;
  final VoidCallback onBack;

  /// Takes back the last change; null (grayed out) when there is none.
  final VoidCallback? onUndo;
  final VoidCallback onInsert;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Container(
    height: heightIn(context),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: EncoreColors.ink,
      border: Border(bottom: BorderSide(color: EncoreColors.divider)),
    ),
    child: PhoneScreen.upright(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: _titleLine,
                child: Row(
                  children: [
                    _back(context.l10n),
                    Expanded(child: _title(context.l10n, centered: true)),
                    // As wide as the arrow: the title is centered.
                    const SizedBox(width: 44),
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _insert(context.l10n),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _undo(context.l10n, labeled: false),
                  const SizedBox(width: 8),
                  _done(context.l10n),
                ],
              ),
            ],
          )
        : LayoutBuilder(
            builder: (context, c) => Row(
              children: [
                _back(context.l10n),
                const SizedBox(width: 8),
                Expanded(child: _title(context.l10n, centered: false)),
                const SizedBox(width: 8),
                _undo(context.l10n, labeled: c.maxWidth >= 720),
                const SizedBox(width: 8),
                _insert(context.l10n),
                const SizedBox(width: 8),
                _done(context.l10n),
              ],
            ),
          ),
  );

  Widget _back(AppLocalizations l10n) => SizedBox.square(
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
  );

  Widget _title(AppLocalizations l10n, {required bool centered}) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: centered
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    children: [
      Text(
        l10n.pagesEditorTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.serif(
          size: centered ? TextSize.title : TextSize.headline,
        ),
      ),
      Text(
        l10n.pagesEditorSubtitle(scoreTitle, pageCount),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textMuted,
        ),
      ),
    ],
  );

  Widget _undo(AppLocalizations l10n, {required bool labeled}) => SoftButton(
    icon: TablerIcons.arrow_back_up,
    label: labeled ? l10n.commonUndo : null,
    tooltip: labeled ? null : l10n.commonUndo,
    onTap: onUndo,
    height: 44,
    radius: 14,
    horizontal: labeled ? 16 : 14,
  );

  Widget _insert(AppLocalizations l10n) => SoftButton(
    icon: TablerIcons.file_plus,
    label: l10n.pagesInsertPages,
    active: insertOpen,
    onTap: onInsert,
    height: 44,
    radius: 14,
  );

  Widget _done(AppLocalizations l10n) => AmberButton(
    label: l10n.commonDone,
    onTap: onDone,
    height: 44,
    radius: 14,
  );
}
