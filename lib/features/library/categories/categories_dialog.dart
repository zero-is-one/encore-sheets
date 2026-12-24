import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../library_actions.dart';
import 'category_detail_pane.dart';
import 'category_list_pane.dart';

/// Opens the categories of library [libraryUid]: the list of them down
/// the left, and everything about the one picked on the right: [pick] (a
/// category's uid) to begin with, or with [startNew] one just made, which
/// goes again if it's left as it was.
Future<void> showCategoriesDialog(
  BuildContext context,
  String libraryUid, {
  String? pick,
  bool startNew = false,
}) {
  final made = startNew
      ? Library.shared.addCategory(libraryUid, context.l10n.categoriesNew)
      : null;
  return showDialog<void>(
    context: context,
    barrierColor: EncoreColors.scrim,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900, maxHeight: 700),
        child: FrostedPanel(
          padding: EdgeInsets.zero,
          child: CategoriesPanel(
            libraryUid: libraryUid,
            pick: pick,
            made: made,
          ),
        ),
      ),
    ),
  );
}

/// The categories editor for library [libraryUid] (see
/// [showCategoriesDialog]). Wide, the list and the picked category sit
/// side by side; narrow, picking a category shows it in place of the list,
/// with a back arrow.
class CategoriesPanel extends StatefulWidget {
  const CategoriesPanel({
    required this.libraryUid,
    this.pick,
    this.made,
    super.key,
  });

  final String libraryUid;

  /// Uid of the category to show first.
  final String? pick;

  /// A category just made for this popup, shown first with its name ready
  /// to type. Deleted on closing if nothing about it was changed.
  final ScoreCategory? made;

  @override
  State<CategoriesPanel> createState() => _CategoriesPanelState();
}

class _CategoriesPanelState extends State<CategoriesPanel> {
  /// Uid of the category shown on the right.
  late String? _picked = widget.made?.uid ?? widget.pick;

  /// Narrow: the picked category is showing instead of the list.
  late bool _open = _picked != null;

  /// Uid of a category just made: its name field starts focused.
  late String? _fresh = widget.made?.uid;

  Library get _lib => Library.shared;

  @override
  void dispose() {
    if (widget.made case final made?) {
      final (lib, library) = (_lib, widget.libraryUid);
      // After the detail pane has saved a name still being typed.
      scheduleMicrotask(() {
        final now = lib
            .categoriesOf(library)
            .where((c) => c.uid == made.uid)
            .firstOrNull;
        if (now != null &&
            now.name == made.name &&
            now.values.isEmpty &&
            now.color == made.color &&
            now.single == made.single) {
          lib.deleteCategory(library, made.uid);
        }
      });
    }
    super.dispose();
  }

  void _new() {
    final c = _lib.addCategory(widget.libraryUid, context.l10n.categoriesNew);
    if (c == null) return;
    setState(() {
      _picked = c.uid;
      _fresh = c.uid;
      _open = true;
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _lib,
    builder: (context, _) {
      final library = _lib.libraryByUid(widget.libraryUid);
      if (library == null) return const SizedBox.shrink();
      final cats = library.categories;
      final picked =
          cats.where((c) => c.uid == _picked).firstOrNull ?? cats.firstOrNull;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(libraryName(context.l10n, library), cats),
          Divider(height: 1, color: EncoreColors.divider),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => box.maxWidth >= 640
                  ? _wide(cats, picked)
                  : _narrow(cats, picked),
            ),
          ),
        ],
      );
    },
  );

  Widget _list(List<ScoreCategory> cats, ScoreCategory? picked) =>
      CategoryListPane(
        libraryUid: widget.libraryUid,
        categories: cats,
        picked: picked?.uid,
        onPick: (uid) => setState(() {
          _picked = uid;
          _open = true;
        }),
        onNew: _new,
      );

  Widget _detail(ScoreCategory c) => CategoryDetailPane(
    key: ValueKey('category:${c.uid}'),
    libraryUid: widget.libraryUid,
    category: c,
    fresh: _fresh == c.uid,
  );

  Widget _empty() => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        context.l10n.categoriesEmpty,
        textAlign: TextAlign.center,
        style: EncoreText.sans(
          size: TextSize.body,
          color: EncoreColors.textTertiary,
        ),
      ),
    ),
  );

  Widget _wide(List<ScoreCategory> cats, ScoreCategory? picked) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(width: 250, child: _list(cats, picked)),
      VerticalDivider(width: 1, color: EncoreColors.divider),
      Expanded(child: picked == null ? _empty() : _detail(picked)),
    ],
  );

  Widget _narrow(List<ScoreCategory> cats, ScoreCategory? picked) {
    if (!_open || picked == null) {
      return cats.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _empty()),
                SizedBox(height: 64, child: _list(cats, null)),
              ],
            )
          : _list(cats, null);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Tooltip(
            message: context.l10n.commonBack,
            child: Tap(
              onTap: () => setState(() => _open = false),
              radius: 12,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: AppIcon(TablerIcons.chevron_left, size: 18),
              ),
            ),
          ),
        ),
        Expanded(child: _detail(picked)),
      ],
    );
  }

  Widget _header(String library, List<ScoreCategory> cats) {
    final l10n = context.l10n;
    final values = cats.fold(0, (n, c) => n + c.values.length);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 10, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  l10n.categoriesTitle,
                  style: EncoreText.serif(size: TextSize.headline),
                ),
                Text(
                  [
                    library,
                    l10n.categoriesCount(cats.length),
                    l10n.categoriesValueCount(values),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Tooltip(
            message: l10n.commonClose,
            child: Tap(
              onTap: () => Navigator.of(context).pop(),
              radius: 12,
              child: const Padding(
                padding: EdgeInsets.all(11),
                child: AppIcon(TablerIcons.x, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
