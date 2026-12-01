import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../ink/ink_text_dialog.dart';
import 'stamp_paint.dart';
import 'stamps.dart';

/// One stamp in the palette. Holding one of the user's own offers Rename
/// and Delete.
class StampTile extends StatelessWidget {
  const StampTile({
    required this.stamp,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final StampDef stamp;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wide = stamp is TextStamp;
    final mine = stamp is MyStamp;
    return Tooltip(
      message: stampLabel(stamp),
      waitDuration: const Duration(milliseconds: 600),
      child: Tap(
        onTap: onTap,
        onLongPress: mine ? () => unawaited(_manage(context)) : null,
        radius: 10,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.18)
            : EncoreColors.white(0.04),
        child: Container(
          constraints: BoxConstraints(minWidth: mine ? 56 : 48),
          height: 46,
          padding: EdgeInsets.symmetric(horizontal: wide ? 10 : 0),
          alignment: Alignment.center,
          child: StampPreview(
            stamp: stamp,
            box: mine ? 36 : 30,
            color: selected ? EncoreColors.amber : Colors.white,
          ),
        ),
      ),
    );
  }

  Future<void> _manage(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final at = box.localToGlobal(
      box.size.bottomLeft(Offset.zero),
      ancestor: overlay,
    );
    final l10n = context.l10n;
    final choice = await showMenu<_StampAction>(
      context: context,
      color: EncoreColors.ink,
      position: RelativeRect.fromRect(
        at & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        for (final a in _StampAction.values)
          PopupMenuItem(
            value: a,
            child: Text(
              a == _StampAction.delete ? l10n.commonDelete : l10n.commonRename,
              style: EncoreText.sans(
                size: 14,
                color: a == _StampAction.delete
                    ? EncoreColors.rose
                    : Colors.white,
              ),
            ),
          ),
      ],
    );
    if (!context.mounted) return;
    final id = stamp.id;
    if (choice == _StampAction.delete) {
      CustomStamps.shared.remove(id);
    } else if (choice == _StampAction.rename) {
      final name = await askInkText(
        context,
        initial: stampLabel(stamp),
        title: l10n.annotationStampRenameTitle,
        action: l10n.commonRename,
        hint: l10n.annotationStampNameHint,
      );
      if (name != null && name.trim().isNotEmpty) {
        CustomStamps.shared.rename(id, name.trim());
      }
    }
  }
}

/// The choices in the menu that holding one of the user's stamps opens.
enum _StampAction { rename, delete }
