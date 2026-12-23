import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/category_colors.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/browse/filters/filter_choices.dart';
import 'category_value_row.dart';

/// The Categories popup's right side: everything about [category]. Its
/// name, its color, whether a score has one value or several, its values
/// in order (rename, drag, merge, delete), a field to add one, and Delete
/// category. [fresh] (just made): the name starts focused and selected.
class CategoryDetailPane extends StatefulWidget {
  const CategoryDetailPane({
    required this.libraryUid,
    required this.category,
    this.fresh = false,
    super.key,
  });

  final String libraryUid;
  final ScoreCategory category;
  final bool fresh;

  @override
  State<CategoryDetailPane> createState() => _CategoryDetailPaneState();
}

class _CategoryDetailPaneState extends State<CategoryDetailPane> {
  late final _name = TextEditingController(text: widget.category.name);
  final _nameFocus = FocusNode();
  final _add = TextEditingController();
  final _addFocus = FocusNode();

  /// Each value's row, kept through a rename: the tap that ends the
  /// rename can be on the row's own menu.
  final _rows = <String, Key>{};

  Library get _lib => Library.shared;
  ScoreCategory get _c => widget.category;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(() {
      if (!_nameFocus.hasFocus) _rename();
    });
    if (widget.fresh) {
      _name.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _name.text.length,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nameFocus.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(CategoryDetailPane old) {
    super.didUpdateWidget(old);
    if (old.category.name != _c.name && !_nameFocus.hasFocus) {
      _name.text = _c.name;
    }
  }

  @override
  void dispose() {
    // Closed mid-edit (another category, Back): save after this frame, not
    // while the tree is being torn down.
    final to = _name.text.trim();
    if (to.isNotEmpty && to != _c.name) {
      final (lib, library, uid) = (_lib, widget.libraryUid, _c.uid);
      Future.microtask(() => lib.editCategory(library, uid, name: to));
    }
    _name.dispose();
    _nameFocus.dispose();
    _add.dispose();
    _addFocus.dispose();
    super.dispose();
  }

  void _rename() {
    final to = _name.text.trim();
    if (to.isEmpty) {
      _name.text = _c.name;
    } else if (to != _c.name) {
      _lib.editCategory(widget.libraryUid, _c.uid, name: to);
    }
  }

  void _addValue() {
    final v = _add.text.trim();
    if (v.isEmpty) return;
    _lib.addCategoryValue(widget.libraryUid, _c.uid, v);
    _add.clear();
    _addFocus.requestFocus();
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    if (await confirmDestructive(
      context,
      title: l10n.categoriesDeleteTitle(_c.name),
      body: l10n.categoriesDeleteBody,
      action: l10n.commonDelete,
    )) {
      _lib.deleteCategory(widget.libraryUid, _c.uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final color = categoryColor(_c.color);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          sliver: SliverList.list(
            children: [
              TextField(
                controller: _name,
                focusNode: _nameFocus,
                onSubmitted: (_) => _nameFocus.unfocus(),
                style: EncoreText.serif(size: TextSize.headline),
                cursorColor: EncoreColors.amber,
                decoration: InputDecoration.collapsed(
                  hintText: l10n.categoriesNameHint,
                  hintStyle: EncoreText.serif(
                    size: TextSize.headline,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _Label(l10n.categoriesColor),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (var i = 0; i < categoryColors.length; i++)
                    _Swatch(
                      color: categoryColors[i],
                      on: _c.color % categoryColors.length == i,
                      onTap: () => _lib.editCategory(
                        widget.libraryUid,
                        _c.uid,
                        color: i,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              _Label(l10n.categoriesEachScore),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilterSegments<bool>(
                  options: [
                    (true, l10n.categoriesOneValue),
                    (false, l10n.categoriesSeveralValues),
                  ],
                  selected: _c.single,
                  onTap: (single) => _lib.editCategory(
                    widget.libraryUid,
                    _c.uid,
                    single: single,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _Label(l10n.categoriesValues),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  l10n.categoriesValuesHint,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverReorderableList(
            itemCount: _c.values.length,
            onReorderItem: (from, to) =>
                _lib.moveCategoryValue(widget.libraryUid, _c.uid, from, to),
            proxyDecorator: (child, _, _) =>
                Material(color: Colors.transparent, child: child),
            itemBuilder: (context, i) => CategoryValueRow(
              key: _rows[_c.values[i]] ??= UniqueKey(),
              libraryUid: widget.libraryUid,
              category: _c,
              value: _c.values[i],
              index: i,
              color: color,
              onRenaming: (to) =>
                  _rows[to] = _rows.remove(_c.values[i]) ?? UniqueKey(),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          sliver: SliverList.list(
            children: [
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: EncoreColors.border),
                ),
                child: Row(
                  spacing: 10,
                  children: [
                    AppIcon(
                      TablerIcons.plus,
                      size: 15,
                      color: EncoreColors.textMuted,
                    ),
                    Expanded(
                      child: TextField(
                        controller: _add,
                        focusNode: _addFocus,
                        onSubmitted: (_) => _addValue(),
                        style: EncoreText.sans(size: TextSize.body),
                        cursorColor: EncoreColors.amber,
                        decoration: InputDecoration.collapsed(
                          hintText: l10n.categoriesAddValue,
                          hintStyle: EncoreText.sans(
                            size: TextSize.body,
                            color: EncoreColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                    Tooltip(
                      message: l10n.commonAdd,
                      child: Tap(
                        onTap: _addValue,
                        radius: 10,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: AppIcon(
                            TablerIcons.corner_down_left,
                            size: 15,
                            color: EncoreColors.amber,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Tap(
                  onTap: () => unawaited(_delete()),
                  radius: 10,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 8,
                      children: [
                        const AppIcon(
                          TablerIcons.trash,
                          size: 15,
                          color: EncoreColors.rose,
                        ),
                        Text(
                          l10n.categoriesDelete,
                          style: EncoreText.sans(
                            size: TextSize.callout,
                            color: EncoreColors.rose,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text.toUpperCase(), style: EncoreText.label()),
  );
}

/// One color to pick, ringed when [on]. 40 pt to tap.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.on, required this.onTap});

  final Color color;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 20,
    child: Container(
      width: 40,
      height: 40,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: on ? Colors.white : Colors.transparent,
          width: 2,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: on
            ? const Center(
                child: AppIcon(
                  TablerIcons.check,
                  size: 13,
                  color: EncoreColors.ink,
                ),
              )
            : null,
      ),
    ),
  );
}
