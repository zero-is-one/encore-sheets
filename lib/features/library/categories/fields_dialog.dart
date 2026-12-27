import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/values/value_merges.dart';
import '../../../core/values/value_vocab.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../library_actions.dart';
import 'category_detail_pane.dart';
import 'category_list_pane.dart';
import 'field_data.dart';
import 'field_detail_pane.dart';

/// Opens the fields of library [libraryUid]: composer, genre and tags,
/// then its own categories, down the left, and everything about the one
/// picked on the right. It begins with [field], with [pick] (a category's
/// uid), or with [startNew] on a category just made, which goes again if
/// it's left as it was.
Future<void> showFieldsDialog(
  BuildContext context,
  String libraryUid, {
  ValueKind? field,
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
          child: FieldsPanel(
            libraryUid: libraryUid,
            field: field,
            pick: pick,
            made: made,
          ),
        ),
      ),
    ),
  );
}

/// The fields editor for library [libraryUid] (see [showFieldsDialog]).
/// Wide, the list and the picked field sit side by side; narrow, picking
/// one shows it in place of the list, with a back arrow.
class FieldsPanel extends StatefulWidget {
  const FieldsPanel({
    required this.libraryUid,
    this.field,
    this.pick,
    this.made,
    super.key,
  });

  final String libraryUid;

  /// The built-in field to show first.
  final ValueKind? field;

  /// Uid of the category to show first.
  final String? pick;

  /// A category just made for this popup, shown first with its name ready
  /// to type. Deleted on closing if nothing about it was changed.
  final ScoreCategory? made;

  @override
  State<FieldsPanel> createState() => _FieldsPanelState();
}

class _FieldsPanelState extends State<FieldsPanel> {
  /// Uid of the category shown on the right; null for [_field].
  late String? _picked = widget.made?.uid ?? widget.pick;
  late ValueKind _field = widget.field ?? ValueKind.composers;

  /// Narrow: the picked field is showing instead of the list.
  late bool _open = _picked != null || widget.field != null;

  /// Uid of a category just made: its name field starts focused.
  late String? _fresh = widget.made?.uid;

  final Library _lib = Library.shared;
  final _merges = ValueMerges.shared;

  /// The built-in fields as last worked out, and whether the library has
  /// changed since.
  var _fields = <ValueKind, FieldData>{};
  bool _stale = true;

  /// The answers about look-alikes have changed too.
  bool _askAgain = true;

  @override
  void initState() {
    super.initState();
    _lib.addListener(_libraryChanged);
    _merges.addListener(_mergesChanged);
  }

  void _libraryChanged() => setState(() => _stale = true);

  void _mergesChanged() => setState(() => _stale = _askAgain = true);

  /// Each built-in field, worked out again only after a change.
  Map<ValueKind, FieldData> _data() {
    if (_stale) {
      _fields = {
        for (final k in ValueKind.values)
          k: FieldData.of(
            widget.libraryUid,
            k,
            was: _askAgain ? null : _fields[k],
          ),
      };
      _stale = _askAgain = false;
    }
    return _fields;
  }

  @override
  void dispose() {
    _lib.removeListener(_libraryChanged);
    _merges.removeListener(_mergesChanged);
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
  Widget build(BuildContext context) {
    final library = _lib.libraryByUid(widget.libraryUid);
    if (library == null) return const SizedBox.shrink();
    final cats = library.categories;
    // One deleted since: wide, back to the first field; narrow, the list.
    final picked = cats.where((c) => c.uid == _picked).firstOrNull;
    final gone = _picked != null && picked == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(libraryName(context.l10n, library), cats),
        Divider(height: 1, color: EncoreColors.divider),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 640
                ? _wide(cats, picked)
                : _narrow(cats, picked, open: _open && !gone),
          ),
        ),
      ],
    );
  }

  /// [showing]: the picked one is on screen, so its row is lit.
  Widget _list(
    List<ScoreCategory> cats,
    ScoreCategory? picked, {
    required bool showing,
  }) => CategoryListPane(
    libraryUid: widget.libraryUid,
    fields: _data(),
    field: showing && picked == null ? _field : null,
    onField: (k) => setState(() {
      _field = k;
      _picked = null;
      _open = true;
    }),
    categories: cats,
    picked: showing ? picked?.uid : null,
    onPick: (uid) => setState(() {
      _picked = uid;
      _open = true;
    }),
    onNew: _new,
  );

  Widget _detail(ScoreCategory? c) => c == null
      ? FieldDetailPane(
          key: ValueKey(_field),
          libraryUid: widget.libraryUid,
          data: _data()[_field]!,
        )
      : CategoryDetailPane(
          key: ValueKey('category:${c.uid}'),
          libraryUid: widget.libraryUid,
          category: c,
          fresh: _fresh == c.uid,
        );

  Widget _wide(List<ScoreCategory> cats, ScoreCategory? picked) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(width: 250, child: _list(cats, picked, showing: true)),
      VerticalDivider(width: 1, color: EncoreColors.divider),
      Expanded(child: _detail(picked)),
    ],
  );

  Widget _narrow(
    List<ScoreCategory> cats,
    ScoreCategory? picked, {
    required bool open,
  }) {
    if (!open) return _list(cats, picked, showing: false);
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
                  l10n.fieldsTitle,
                  style: EncoreText.serif(size: TextSize.headline),
                ),
                Text(
                  [
                    library,
                    if (cats.isNotEmpty) l10n.categoriesCount(cats.length),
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
