import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/confirm_dialog.dart';

/// Deletes [category] from library [libraryUid], and so from its scores,
/// once the user agrees.
Future<void> deleteCategory(
  BuildContext context,
  String libraryUid,
  ScoreCategory category,
) async {
  final l10n = context.l10n;
  if (await confirmDestructive(
    context,
    title: l10n.categoriesDeleteTitle(category.name),
    body: l10n.categoriesDeleteBody,
    action: l10n.commonDelete,
  )) {
    Library.shared.deleteCategory(libraryUid, category.uid);
  }
}
