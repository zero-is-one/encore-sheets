import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/models/music_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../categories/categories_dialog.dart';
import '../library_actions.dart';

const _new = '+new';
const _manage = '+manage:';
const _rename = '+rename';
const _categories = '+categories';
const _delete = '+delete';

/// Opens the library menu under [anchor]: All Libraries (once there are
/// two or more) and every library with its score count and a check on the
/// one shown, then New library. Each library's ⋯ opens Rename and Delete
/// for it (no Delete for the last one).
Future<void> showLibraryMenu(BuildContext anchor) async {
  final l10n = anchor.l10n;
  final library = Library.shared;
  final one = library.hasOneLibrary;
  final current = library.current;
  final scores = library.scores;
  final v = await _show<String>(anchor, [
    if (!one)
      _item(
        '',
        l10n.libraryAll,
        checked: current.isEmpty,
        count: scores.length,
      ),
    for (final l in library.libraries)
      _item(
        l.uid,
        libraryName(l10n, l),
        checked: one || l.uid == current,
        count: one
            ? scores.length
            : scores.where((s) => s.libraries.contains(l.uid)).length,
        manage: '$_manage${l.uid}',
        manageTooltip: l10n.libraryOptionsTooltip,
      ),
    const PopupMenuDivider(),
    _item(_new, l10n.libraryNew, icon: TablerIcons.plus),
  ]);
  if (v == null || !anchor.mounted) return;
  if (v == _new) return newLibrary(anchor);
  if (v.startsWith(_manage)) {
    final l = library.libraryByUid(v.substring(_manage.length));
    if (l != null) await _showManage(anchor, l);
    return;
  }
  library.switchLibrary(v);
}

/// Rename, Categories and (unless it's the last library) Delete for [l].
Future<void> _showManage(BuildContext anchor, MusicLibrary l) async {
  final l10n = anchor.l10n;
  final v = await _show<String>(anchor, [
    _item(_rename, l10n.libraryRename, icon: TablerIcons.pencil),
    _item(_categories, l10n.categoriesMenu, icon: TablerIcons.category),
    if (!Library.shared.hasOneLibrary)
      _item(
        _delete,
        l10n.libraryDelete,
        icon: TablerIcons.trash,
        color: EncoreColors.rose,
      ),
  ]);
  if (!anchor.mounted) return;
  switch (v) {
    case _rename:
      unawaited(askRenameLibrary(anchor, l));
    case _categories:
      unawaited(showCategoriesDialog(anchor, l.uid));
    case _delete:
      unawaited(askDeleteLibrary(anchor, l));
  }
}

Future<T?> _show<T>(BuildContext anchor, List<PopupMenuEntry<T>> items) {
  final box = anchor.findRenderObject()! as RenderBox;
  final overlay = Overlay.of(anchor).context.findRenderObject()! as RenderBox;
  final rect = Rect.fromPoints(
    box.localToGlobal(box.size.bottomLeft(Offset.zero), ancestor: overlay),
    box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
  );
  return showMenu<T>(
    context: anchor,
    position: RelativeRect.fromRect(rect, Offset.zero & overlay.size),
    color: EncoreColors.ink,
    constraints: const BoxConstraints(minWidth: 220, maxWidth: 300),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: EncoreColors.border),
    ),
    items: items,
  );
}

PopupMenuItem<String> _item(
  String value,
  String label, {
  IconData? icon,
  bool checked = false,
  Color? color,
  int? count,
  String? manage,
  String? manageTooltip,
}) => PopupMenuItem(
  value: value,
  height: 40,
  child: Builder(
    builder: (context) => Row(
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
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(size: TextSize.callout, color: color),
          ),
        ),
        if (count != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12),
            child: Text(
              context.l10n.libraryCount(count),
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        if (manage != null)
          Tooltip(
            message: manageTooltip,
            child: Tap(
              radius: 8,
              onTap: () => Navigator.of(context).pop(manage),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: AppIcon(
                  TablerIcons.dots,
                  size: 14,
                  color: EncoreColors.textTertiary,
                ),
              ),
            ),
          ),
      ],
    ),
  ),
);
