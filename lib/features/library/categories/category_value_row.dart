import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/values/value_match.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/color_dot.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/encore_widgets.dart';

/// One value of a category in the Categories popup: a handle to drag it
/// to a new place, its name to rename in place, how many scores have it,
/// and a ⋯ menu to merge it into another value (with Undo) or delete it.
class CategoryValueRow extends StatefulWidget {
  const CategoryValueRow({
    required this.libraryUid,
    required this.category,
    required this.value,
    required this.index,
    required this.color,
    required this.onRenaming,
    super.key,
  });

  final String libraryUid;
  final ScoreCategory category;
  final String value;

  /// Its place in the list, for dragging.
  final int index;
  final Color color;

  /// The value is about to get this name: the row should stay its row.
  final ValueChanged<String> onRenaming;

  @override
  State<CategoryValueRow> createState() => _CategoryValueRowState();
}

class _CategoryValueRowState extends State<CategoryValueRow> {
  late final _name = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  Library get _lib => Library.shared;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) unawaited(_rename());
    });
  }

  @override
  void didUpdateWidget(CategoryValueRow old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !_focus.hasFocus) {
      _name.text = widget.value;
    }
  }

  @override
  void dispose() {
    // Closed mid-edit: save after this frame, not while the tree is being
    // torn down. A name another value has would merge the two, which it
    // can't ask about any more, so that one is dropped.
    final to = _name.text.trim();
    final from = widget.value;
    if (to.isNotEmpty && to != from) {
      final (lib, library, uid) = (
        _lib,
        widget.libraryUid,
        widget.category.uid,
      );
      Future.microtask(() {
        final now = lib
            .categoriesOf(library)
            .where((c) => c.uid == uid)
            .firstOrNull;
        if (now == null || !now.values.contains(from)) return;
        final other = now.valueLike(to);
        if (other != null && !sameValue(other, from)) return;
        lib.renameCategoryValue(library, uid, from, to);
      });
    }
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Renames the value to what was typed. A name the category already has
  /// would merge the two, so that asks first; declined, the name goes back.
  Future<void> _rename() async {
    final to = _name.text.trim();
    if (to.isEmpty) {
      _name.text = widget.value;
      return;
    }
    if (to == widget.value) return;
    final other = widget.category.valueLike(to);
    if (other != null && !sameValue(other, widget.value)) {
      final l10n = context.l10n;
      final ok = await confirmDestructive(
        context,
        title: l10n.categoriesMergeTitle(widget.value, other),
        body: l10n.categoriesMergeBody(_count, other),
        action: l10n.categoriesMerge,
      );
      if (!mounted) return;
      if (!ok) {
        _name.text = widget.value;
        return;
      }
    } else {
      widget.onRenaming(to);
    }
    _lib.renameCategoryValue(
      widget.libraryUid,
      widget.category.uid,
      widget.value,
      to,
    );
  }

  /// How many scores have the value.
  int get _count =>
      _lib.categoryCount(widget.libraryUid, widget.category.uid, widget.value);

  /// Merges the value into [into] at once, with a toast whose Undo puts
  /// back every score's values as they were.
  void _merge(String into) {
    final undo = _lib.mergeCategoryValue(
      widget.libraryUid,
      widget.category.uid,
      widget.value,
      into,
    );
    showUndoToast(
      context,
      context.l10n.categoriesMerged(widget.value, into),
      undo,
    );
  }

  Future<void> _delete(int count) async {
    final l10n = context.l10n;
    if (count > 0 &&
        !await confirmDestructive(
          context,
          title: l10n.categoriesDeleteValueTitle(widget.value),
          body: l10n.categoriesDeleteValueBody(count),
          action: l10n.commonDelete,
        )) {
      return;
    }
    _lib.deleteCategoryValue(
      widget.libraryUid,
      widget.category.uid,
      widget.value,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final count = _count;
    final others = [
      for (final v in widget.category.values)
        if (v != widget.value) v,
    ];
    return Container(
      height: 48,
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: EncoreColors.fillFaint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: widget.index,
            child: MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: AppIcon(
                  TablerIcons.grip_vertical,
                  size: 16,
                  color: EncoreColors.textMuted,
                ),
              ),
            ),
          ),
          ColorDot(color: widget.color, size: 8),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _name,
              focusNode: _focus,
              onSubmitted: (_) => _focus.unfocus(),
              style: EncoreText.sans(size: TextSize.body),
              cursorColor: EncoreColors.amber,
              decoration: const InputDecoration.collapsed(hintText: ''),
            ),
          ),
          Text(
            l10n.categoriesScores(count),
            style: EncoreText.sans(
              size: TextSize.caption,
              color: EncoreColors.textMuted,
            ),
          ),
          PopupMenuButton<VoidCallback>(
            tooltip: l10n.categoriesValueOptions,
            color: EncoreColors.ink,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: EncoreColors.border),
            ),
            onSelected: (run) => run(),
            itemBuilder: (context) => [
              for (final v in others)
                PopupMenuItem(
                  height: 40,
                  value: () => _merge(v),
                  child: Text(
                    l10n.categoriesMergeInto(v),
                    style: EncoreText.sans(size: TextSize.callout),
                  ),
                ),
              if (others.isNotEmpty) const PopupMenuDivider(),
              PopupMenuItem(
                height: 40,
                value: () => unawaited(_delete(count)),
                child: Text(
                  l10n.categoriesDeleteValue,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    color: EncoreColors.rose,
                  ),
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: AppIcon(
                TablerIcons.dots,
                size: 16,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
