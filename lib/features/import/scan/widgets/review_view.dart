import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../scan_models.dart';
import '../scan_namer.dart';
import 'corner_editor.dart';
import 'scan_controls.dart';
import 'scan_page_strip.dart';

/// Window width from which the controls move into a side panel.
const _sidePanelWidth = 760.0;

/// Review step: the selected page with its crop handles, the page strip
/// and the output settings.
class ReviewView extends StatelessWidget {
  const ReviewView({
    required this.session,
    required this.page,
    required this.names,
    required this.onClose,
    required this.onAddPage,
    required this.onSave,
    super.key,
  });

  final ScanSession session;
  final ScanPageBuilder page;
  final ScanNamer names;
  final VoidCallback onClose;
  final VoidCallback onAddPage;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return LayoutBuilder(
      builder: (context, c) {
        final wide = c.maxWidth >= _sidePanelWidth;
        final editor = Padding(
          padding: const EdgeInsets.all(28),
          child: session.count == 0
              ? Center(
                  child: Text(
                    l10n.scanNoPagesYet,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                )
              : CornerEditor(session: session, page: page),
        );
        final strip = DecoratedBox(
          decoration: BoxDecoration(
            color: EncoreColors.ink,
            border: Border(top: BorderSide(color: EncoreColors.divider)),
          ),
          child: ScanPageStrip(session: session, page: page, onAdd: onAddPage),
        );
        ScanControls controls({required bool compact}) => ScanControls(
          session: session,
          names: names,
          onAddPage: onAddPage,
          onSave: onSave,
          compact: compact,
        );
        return Column(
          children: [
            _header(l10n),
            Expanded(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              Expanded(child: editor),
                              strip,
                            ],
                          ),
                        ),
                        Container(
                          width: 320,
                          decoration: BoxDecoration(
                            color: EncoreColors.ink,
                            border: BorderDirectional(
                              start: BorderSide(color: EncoreColors.divider),
                            ),
                          ),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: controls(compact: false),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(child: editor),
                        strip,
                        Container(
                          color: EncoreColors.ink,
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          child: controls(compact: true),
                        ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _header(AppLocalizations l10n) => Container(
    height: 64,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: EncoreColors.ink,
      border: Border(bottom: BorderSide(color: EncoreColors.divider)),
    ),
    child: Row(
      children: [
        SizedBox.square(
          dimension: 44,
          child: Tap(
            onTap: onClose,
            radius: 8,
            child: Center(
              child: AppIcon(
                TablerIcons.x,
                size: 16,
                color: EncoreColors.textSecondary,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        const AppIcon(TablerIcons.scan, size: 18, color: EncoreColors.amber),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            l10n.scanReviewTitle,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.serif(size: TextSize.headline),
          ),
        ),
        Text(
          session.count == 0
              ? l10n.scanNoPages
              : l10n.scanPageOf(session.selectedIndex + 1, session.count),
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
        ),
        const SizedBox(width: 12),
      ],
    ),
  );
}
