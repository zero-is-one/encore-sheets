import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/window_mode.dart';
import '../../library/empty_library_screen.dart';
import '../browse/delete_with_undo.dart';
import '../open_reader.dart';
import '../reader_models.dart';

/// Shown in place of a score whose PDF won't open (damaged, password
/// protected, or still copying from another device), laid out like the
/// missing-PDF notice. Back leaves (when there's somewhere to go back to),
/// Try again opens it again, Open library reads another score with the
/// Scores list open, and Remove from library moves it to the Trash.
class PdfOpenFailedNotice extends StatelessWidget {
  const PdfOpenFailedNotice({
    required this.score,
    required this.onRetry,
    super.key,
  });

  final Score score;
  final VoidCallback onRetry;

  /// Leaves this score for the library: another score's reader, with the
  /// Scores list open, or the first-import screen when there's none.
  void _openLibrary(BuildContext context) {
    final library = Library.shared;
    bool other(Score s) => s.id != score.id && !library.isTrashed(s.id);
    final next =
        library.visibleScores.where(other).firstOrNull ??
        library.scores.where(other).firstOrNull;
    if (next != null) {
      replaceReader(context, next, instant: true, pop: ReaderPop.scores);
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const EmptyLibraryScreen()),
    );
  }

  Future<void> _remove(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await confirmDestructive(
      context,
      title: l10n.scorePdfRemoveTitle(score.title),
      body: l10n.scorePdfRemoveBody(Library.keepDays),
      action: l10n.commonRemove,
    );
    if (!ok || !context.mounted) return;
    // The library may be empty now, or the next PDF not open either.
    trashScoresWithUndo(context, [score.id], openTrash: false);
    _openLibrary(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final canGoBack = Navigator.of(context).canPop();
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
                    color: EncoreColors.amber,
                  ),
                  Text(
                    l10n.scorePdfWontOpenTitle(score.title),
                    textAlign: TextAlign.center,
                    style: EncoreText.serif(size: TextSize.headline),
                  ),
                  Text(
                    l10n.scorePdfWontOpenBody,
                    textAlign: TextAlign.center,
                    style: EncoreText.sans(
                      size: TextSize.body,
                      color: EncoreColors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (canGoBack)
                        SoftButton(
                          label: l10n.commonBack,
                          icon: TablerIcons.arrow_left,
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                      SoftButton(
                        label: l10n.commonRetry,
                        icon: TablerIcons.refresh,
                        onTap: onRetry,
                      ),
                      AmberButton(
                        label: l10n.scorePdfOpenLibrary,
                        icon: TablerIcons.books,
                        onTap: () => _openLibrary(context),
                      ),
                    ],
                  ),
                  // A score window only views: the main app removes.
                  if (!WindowMode.scoreWindow)
                    Tap(
                      onTap: () => _remove(context),
                      radius: 10,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Text(
                          l10n.scorePdfRemove,
                          style: EncoreText.sans(
                            size: TextSize.body,
                            weight: FontWeight.w500,
                            color: EncoreColors.rose,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
