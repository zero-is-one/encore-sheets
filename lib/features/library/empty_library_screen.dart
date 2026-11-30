import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/sample_data/sample_library.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/theme/encore_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/encore_mark.dart';
import '../../core/widgets/encore_widgets.dart';
import '../import/import_actions.dart';
import '../import/scan/scan_screen.dart';
import '../import/templates.dart';
import '../reader/open_reader.dart';

/// Shown when the library has no scores: import a PDF, scan, or start from
/// a blank template. The first score added opens in the reader.
class EmptyLibraryScreen extends StatelessWidget {
  const EmptyLibraryScreen({super.key});

  Future<void> _then(BuildContext context, Future<List<Score>> added) async {
    try {
      final scores = await added;
      if (scores.isNotEmpty && context.mounted) {
        replaceReader(context, scores.first);
      }
    } on Object catch (e) {
      if (context.mounted) showAppToast(context, 'Import failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String label, VoidCallback onTap) => SizedBox(
      width: 280,
      height: 52,
      child: Tap(
        onTap: onTap,
        radius: 14,
        color: EncoreColors.white(0.08),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            AppIcon(icon, size: 16, color: EncoreColors.amber),
            Text(label, style: EncoreText.sans(size: 14.5)),
          ],
        ),
      ),
    );
    return Scaffold(
      backgroundColor: EncoreColors.stage,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: [
              const EncoreMark(size: 56, color: EncoreColors.amber),
              const SizedBox(height: 6),
              Text('Your library is empty', style: EncoreText.serif(size: 26)),
              Text(
                'Add a score to start reading.',
                style: EncoreText.sans(
                  size: 14,
                  color: EncoreColors.white(0.6),
                ),
              ),
              const SizedBox(height: 10),
              button(
                TablerIcons.file_type_pdf,
                'Import PDFs or images',
                () => _then(context, importFromFiles()),
              ),
              button(
                TablerIcons.camera,
                'Scan with camera',
                () => ScanScreen.open(context),
              ),
              button(
                TablerIcons.file_music,
                'Blank staff paper',
                () => _then(
                  context,
                  createFromTemplate(ScoreTemplate.staff).then((s) => [s]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
