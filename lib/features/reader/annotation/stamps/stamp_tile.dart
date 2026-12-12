import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../ink/ink_text_dialog.dart';
import 'stamp_paint.dart';
import 'stamps.dart';

/// One stamp in the palette, starred when it's a favourite. Holding it
/// (or a right click) offers Add to / Remove from favourites, and for the
/// user's own stamps Rename and Delete.
class StampTile extends StatefulWidget {
  const StampTile({
    required this.stamp,
    required this.chosen,
    required this.onTap,
    super.key,
  });

  final StampDef stamp;

  /// The id of the stamp picked: this tile is lit when it's [stamp]'s.
  final ValueListenable<String> chosen;
  final VoidCallback onTap;

  @override
  State<StampTile> createState() => _StampTileState();
}

class _StampTileState extends State<StampTile> {
  late bool _selected = _isChosen;

  StampDef get stamp => widget.stamp;
  bool get _isChosen => widget.chosen.value == widget.stamp.id;

  @override
  void initState() {
    super.initState();
    widget.chosen.addListener(_sync);
  }

  @override
  void didUpdateWidget(StampTile old) {
    super.didUpdateWidget(old);
    if (old.chosen != widget.chosen) {
      old.chosen.removeListener(_sync);
      widget.chosen.addListener(_sync);
    }
    _selected = _isChosen;
  }

  @override
  void dispose() {
    widget.chosen.removeListener(_sync);
    super.dispose();
  }

  /// Picking another stamp rebuilds only the tile it leaves and the one
  /// it lights, not the whole palette.
  void _sync() {
    if (_isChosen != _selected) setState(() => _selected = _isChosen);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final wide = stamp is TextStamp;
    final mine = stamp is MyStamp;
    final starred = StampPrefs.shared.isFavourite(stamp.id);
    return Tooltip(
      message: stampLabel(stamp),
      waitDuration: const Duration(milliseconds: 600),
      child: GestureDetector(
        onSecondaryTap: () => unawaited(_manage(context)),
        child: Tap(
          onTap: widget.onTap,
          onLongPress: () => unawaited(_manage(context)),
          radius: 10,
          color: selected
              ? EncoreColors.amber.withValues(alpha: 0.18)
              : EncoreColors.fillFaint,
          child: Stack(
            children: [
              Container(
                constraints: BoxConstraints(minWidth: mine ? 56 : 48),
                height: 46,
                padding: EdgeInsets.symmetric(horizontal: wide ? 10 : 0),
                // Only as wide as the stamp: in a Wrap, an aligned box would
                // stretch across the row.
                child: Center(
                  widthFactor: 1,
                  child: StampPreview(
                    stamp: stamp,
                    box: mine ? 36 : 30,
                    color: selected ? EncoreColors.amber : Colors.white,
                  ),
                ),
              ),
              if (starred)
                const Positioned(
                  top: 3,
                  right: 3,
                  child: AppIcon(
                    TablerIcons.star_filled,
                    size: 8,
                    color: EncoreColors.amber,
                  ),
                ),
            ],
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
    final id = stamp.id;
    final prefs = StampPrefs.shared;
    final choice = await showMenu<_StampAction>(
      context: context,
      color: EncoreColors.ink,
      position: RelativeRect.fromRect(
        at & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: [
        for (final a in _StampAction.values)
          if (stamp is MyStamp || a == _StampAction.favourite)
            PopupMenuItem(
              value: a,
              child: Text(
                switch (a) {
                  _StampAction.favourite =>
                    prefs.isFavourite(id)
                        ? l10n.browseRemoveFromFavorites
                        : l10n.browseAddToFavorites,
                  _StampAction.rename => l10n.commonRename,
                  _StampAction.delete => l10n.commonDelete,
                },
                style: EncoreText.sans(
                  size: TextSize.body,
                  color: a == _StampAction.delete
                      ? EncoreColors.rose
                      : Colors.white,
                ),
              ),
            ),
      ],
    );
    if (!context.mounted) return;
    switch (choice) {
      case _StampAction.favourite:
        prefs.toggleFavourite(id);
      case _StampAction.delete:
        final stamps = CustomStamps.shared;
        final mine = stamps.byId(id);
        final at = mine == null ? -1 : stamps.items.indexOf(mine);
        final favourite = prefs.isFavourite(id);
        stamps.remove(id);
        prefs.forget(id);
        if (mine == null) return;
        showUndoToast(context, l10n.annotationStampDeleted, () {
          stamps.restore(mine, at);
          if (favourite && !prefs.isFavourite(id)) prefs.toggleFavourite(id);
        });
      case _StampAction.rename:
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
      case null:
    }
  }
}

/// The choices in the menu that holding a stamp opens.
enum _StampAction { favourite, rename, delete }
