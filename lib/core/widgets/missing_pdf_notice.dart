import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../models/score.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'encore_widgets.dart';

/// Shown in place of a score whose PDF is missing from the library folder,
/// so other music never shows under its title. Back leaves the screen, when
/// there's somewhere to go back to; Open library ([onOpenLibrary], given by
/// the reader) picks another score.
class MissingPdfNotice extends StatelessWidget {
  const MissingPdfNotice({required this.score, this.onOpenLibrary, super.key});

  final Score score;
  final VoidCallback? onOpenLibrary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ColoredBox(
      color: EncoreColors.stage,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 14,
                children: [
                  const AppIcon(
                    TablerIcons.file_alert,
                    size: 40,
                    color: EncoreColors.attention,
                  ),
                  Text(
                    l10n.scorePdfMissingTitle(score.title),
                    textAlign: TextAlign.center,
                    style: EncoreText.serif(size: TextSize.headline),
                  ),
                  Text(
                    l10n.scorePdfMissingBody,
                    textAlign: TextAlign.center,
                    style: EncoreText.sans(
                      size: TextSize.body,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  NoticeWaysOut(onOpenLibrary: onOpenLibrary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Back (when there's somewhere to go back to) and Open library, under a
/// notice shown in place of a score.
class NoticeWaysOut extends StatelessWidget {
  const NoticeWaysOut({required this.onOpenLibrary, super.key});

  final VoidCallback? onOpenLibrary;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 10,
    runSpacing: 10,
    children: [
      if (Navigator.of(context).canPop())
        SoftButton(
          label: context.l10n.commonBack,
          icon: TablerIcons.arrow_left,
          onTap: () => Navigator.of(context).maybePop(),
        ),
      if (onOpenLibrary case final open?)
        AmberButton(
          label: context.l10n.scorePdfOpenLibrary,
          icon: TablerIcons.books,
          onTap: open,
        ),
    ],
  );
}
