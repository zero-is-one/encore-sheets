import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/models/music_library.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../reader/annotation/ink/ink_text_dialog.dart';

/// [l]'s name as shown: "My library" (in the app's language) for the
/// starter library until it's renamed.
String libraryName(AppLocalizations l10n, MusicLibrary l) =>
    l.name.isEmpty ? l10n.libraryMyLibrary : l.name;

/// Asks for a name and makes a library, which then shows.
Future<void> newLibrary(BuildContext context) async {
  final l10n = context.l10n;
  final name = await askInkText(
    context,
    title: l10n.libraryNewTitle,
    action: l10n.libraryCreate,
    hint: l10n.libraryNameHint,
  );
  if (name == null || name.trim().isEmpty) return;
  Library.shared.addLibrary(name);
}

/// Asks for a new name for [library].
Future<void> askRenameLibrary(
  BuildContext context,
  MusicLibrary library,
) async {
  final l10n = context.l10n;
  final name = await askInkText(
    context,
    initial: libraryName(l10n, library),
    title: l10n.libraryRenameTitle,
    action: l10n.commonSave,
    hint: l10n.libraryNameHint,
  );
  if (name == null || name.trim().isEmpty) return;
  Library.shared.renameLibrary(library.uid, name);
}

/// Deletes [library], once confirmed. Its scores and setlists stay.
Future<void> askDeleteLibrary(
  BuildContext context,
  MusicLibrary library,
) async {
  final l10n = context.l10n;
  final ok = await confirmDestructive(
    context,
    title: l10n.libraryDeleteTitle(libraryName(l10n, library)),
    body: l10n.libraryDeleteBody,
    action: l10n.commonDelete,
  );
  if (ok) Library.shared.deleteLibrary(library.uid);
}
