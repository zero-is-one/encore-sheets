import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../models/score.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'missing_pdf_notice.dart';

/// Shown in place of a score whose PDF is still downloading from a
/// restore. It goes away by itself once the PDF is here. Until then it has
/// the ways out of [MissingPdfNotice].
class ArrivingPdfNotice extends StatelessWidget {
  const ArrivingPdfNotice({required this.score, this.onOpenLibrary, super.key});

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
                  const CircularProgressIndicator(color: EncoreColors.amber),
                  Text(
                    l10n.scorePdfArrivingTitle(score.title),
                    textAlign: TextAlign.center,
                    style: EncoreText.serif(size: TextSize.headline),
                  ),
                  Text(
                    l10n.scorePdfArrivingBody,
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
