import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/app_toast.dart';
import '../../import/import_actions.dart';
import '../../import/scan/scan_screen.dart';
import '../../import/widgets/import_menu.dart';
import '../open_reader.dart';
import '../settings/app_prefs.dart';

/// The top bar's Import menu: every way to add scores. A single new score
/// opens in the reader; several are named in a toast. The menu stays up
/// while an import runs (behind the picker or scanner), then closes.
class ImportPopover extends StatelessWidget {
  const ImportPopover({required this.onDismiss, super.key});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => ImportMenu(
    onSource: (s) => _import(context, s),
    onTemplate: (t) =>
        _imported(context, createFromTemplate(t).then((s) => [s])),
  );

  Future<void> _import(BuildContext context, ImportSource source) async {
    if (Restrictions.shared.locks(Restriction.importShare)) {
      showAppToast(context, context.l10n.browseImportsLocked);
      return onDismiss();
    }
    switch (source) {
      case ImportSource.scan:
        await ScanScreen.open(context);
      case ImportSource.catalog:
        await openCatalog();
      case ImportSource.files || ImportSource.cloud:
        if (!context.mounted) return;
        return _imported(context, importFromFiles(context.l10n));
    }
    onDismiss();
  }

  /// Waits for [scores] to import, then opens the only one, or names how
  /// many were added.
  Future<void> _imported(
    BuildContext context,
    Future<List<Score>> scores,
  ) async {
    final List<Score> added;
    try {
      added = await scores;
    } on Object catch (e) {
      if (context.mounted) {
        showAppToast(context, context.l10n.libraryImportFailed('$e'));
      }
      return onDismiss();
    }
    if (!context.mounted) return;
    if (added.length == 1) return replaceReader(context, added.first);
    if (added.isNotEmpty) {
      showAppToast(context, context.l10n.browseScoresAdded(added.length));
    }
    onDismiss();
  }
}
