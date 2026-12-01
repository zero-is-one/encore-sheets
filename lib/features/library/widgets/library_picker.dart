import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../library_actions.dart';

/// The library being shown ("All Libraries" or one library's name) above
/// the Scores and Setlists lists. Tapping it picks another library, makes
/// a new one, or renames or deletes the one shown.
class LibraryPicker extends StatelessWidget {
  const LibraryPicker({super.key});

  static const _new = '+new';
  static const _rename = '+rename';
  static const _delete = '+delete';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Library.shared,
    builder: (context, _) => _menu(context),
  );

  Widget _menu(BuildContext context) {
    final l10n = context.l10n;
    final library = Library.shared;
    final current = library.currentLibrary;
    PopupMenuItem<String> item(
      String value,
      String label, {
      IconData? icon,
      bool checked = false,
      Color? color,
    }) => PopupMenuItem(
      value: value,
      height: 40,
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: checked
                ? const AppIcon(
                    TablerIcons.check,
                    size: 14,
                    color: EncoreColors.amber,
                  )
                : icon == null
                ? null
                : AppIcon(icon, size: 14, color: color ?? Colors.white),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: 13, color: color),
            ),
          ),
        ],
      ),
    );
    return PopupMenuButton<String>(
      tooltip: l10n.libraryPickerTooltip,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.white(0.1)),
      ),
      onSelected: (v) => switch (v) {
        _new => unawaited(newLibrary(context)),
        _rename => unawaited(renameCurrentLibrary(context)),
        _delete => unawaited(deleteCurrentLibrary(context)),
        _ => library.switchLibrary(v),
      },
      itemBuilder: (_) => [
        item('', l10n.libraryAll, checked: current == null),
        for (final l in library.libraries)
          item(l.uid, l.name, checked: l.uid == current?.uid),
        const PopupMenuDivider(),
        item(_new, l10n.libraryNew, icon: TablerIcons.plus),
        if (current != null) ...[
          item(_rename, l10n.libraryRename, icon: TablerIcons.pencil),
          item(
            _delete,
            l10n.libraryDelete,
            icon: TablerIcons.trash,
            color: EncoreColors.rose,
          ),
        ],
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              TablerIcons.books,
              size: 13,
              color: current == null
                  ? EncoreColors.white(0.55)
                  : EncoreColors.amber,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                current?.name ?? l10n.libraryAll,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.label(
                  size: 11,
                  color: current == null
                      ? EncoreColors.white(0.55)
                      : EncoreColors.amber,
                ),
              ),
            ),
            const SizedBox(width: 4),
            AppIcon(
              TablerIcons.chevron_down,
              size: 11,
              color: EncoreColors.white(0.45),
            ),
          ],
        ),
      ),
    );
  }
}
