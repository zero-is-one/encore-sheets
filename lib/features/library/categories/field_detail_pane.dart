import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/values/look_alikes.dart';
import '../../../core/values/value_match.dart';
import '../../../core/values/value_merges.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'field_data.dart';
import 'field_name_row.dart';
import 'fields_window_parts.dart';
import 'look_alike_card.dart';
import 'merge_choice.dart';
import 'merge_dialog.dart';
import 'past_merges_dialog.dart';

/// The Fields window's right side for a built-in field: the names that
/// look alike, to answer one by one, then every name, to merge or rename
/// by hand, and the way to past merges.
class FieldDetailPane extends StatefulWidget {
  const FieldDetailPane({
    required this.libraryUid,
    required this.data,
    super.key,
  });

  final String libraryUid;
  final FieldData data;

  @override
  State<FieldDetailPane> createState() => _FieldDetailPaneState();
}

class _FieldDetailPaneState extends State<FieldDetailPane> {
  final _search = TextEditingController();

  /// The look-alikes opened by hand. Else the first ones are open.
  String? _open;

  /// The open look-alikes were closed: none are open.
  bool _closed = false;

  /// The names ticked to merge; null when not ticking.
  Set<String>? _ticked;

  FieldData get _data => widget.data;

  static String _id(LookAlikes a) => a.values.join('\n');

  @override
  void didUpdateWidget(FieldDetailPane old) {
    super.didUpdateWidget(old);
    _ticked?.retainWhere(_data.scores.containsKey);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Merges as [draft] says, with Undo. [alike]: from the look-alikes, so
  /// the names left out of it aren't the same as the rest.
  void _merge(MergeDraft draft, {bool alike = false}) {
    final l10n = context.l10n;
    final merges = ValueMerges.shared;
    final into = draft.into(_data.kind);
    final joins = _data.count(into) > 0;
    final done = Library.shared.mergeValues(
      widget.libraryUid,
      _data.kind,
      draft.on,
      into,
    );
    if (done == null) return;
    final apart = [
      if (alike)
        for (final n in draft.names)
          if (!draft.on.contains(n) && n != into)
            merges.setApart(_data.kind, [into, n]),
    ];
    showUndoToast(
      context,
      switch (done.from) {
        [final one] when !joins => l10n.fieldsRenamed(one, into),
        [final one] => l10n.categoriesMerged(one, into),
        final many => l10n.fieldsMergedMany(many.length, into),
      },
      () {
        apart.forEach(merges.askAgain);
        Library.shared.undoMerge(done);
      },
    );
  }

  void _notSame(LookAlikes a) {
    final apart = ValueMerges.shared.setApart(_data.kind, a.values);
    showUndoToast(
      context,
      context.l10n.fieldsMarkedNotSame,
      () => ValueMerges.shared.askAgain(apart),
    );
  }

  Future<void> _ask(MergeDraft draft) async {
    final asked = await askMerge(context, _data, draft);
    if (asked == null || !mounted) return;
    _merge(asked);
    setState(() => _ticked = null);
  }

  /// The most used of the ticked names is the one to keep at first.
  void _mergeTicked() {
    final names = _data.names.where(_ticked!.contains).toList();
    unawaited(
      _ask(
        MergeDraft(
          names,
          keep: names.reduce((a, b) => _data.count(b) > _data.count(a) ? b : a),
        ),
      ),
    );
  }

  void _tick(String name) => setState(() {
    final now = _ticked ??= {};
    if (!now.remove(name)) now.add(name);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ticked = _ticked;
    final words = foldValue(_search.text);
    final names = words.isEmpty
        ? _data.names
        : [
            for (final n in _data.names)
              if (foldValue(n).contains(words)) n,
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                sliver: SliverList.list(
                  children: [
                    Text(
                      _data.kind.label(l10n),
                      style: EncoreText.serif(size: TextSize.headline),
                    ),
                    const SizedBox(height: 14),
                    if (_data.names.isEmpty)
                      Text(
                        l10n.fieldsEmptyField,
                        style: EncoreText.sans(
                          size: TextSize.body,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                    if (ticked == null) ..._alike(l10n),
                    if (_data.names.isNotEmpty) ..._allHeader(l10n, ticked),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverFixedExtentList.builder(
                  itemExtent: FieldNameRow.extent,
                  itemCount: names.length,
                  itemBuilder: (context, i) {
                    final n = names[i];
                    return FieldNameRow(
                      name: n,
                      count: _data.count(n),
                      ticked: ticked?.contains(n),
                      onTick: () => _tick(n),
                      onRename: () => unawaited(_ask(MergeDraft.rename(n))),
                    );
                  },
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 8, 20, 20),
                sliver: SliverToBoxAdapter(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FieldsLink(
                      label: l10n.fieldsPast,
                      icon: TablerIcons.history,
                      quiet: true,
                      onTap: () =>
                          unawaited(showPastMerges(context, widget.libraryUid)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (ticked != null) _bar(l10n, ticked),
      ],
    );
  }

  List<Widget> _alike(AppLocalizations l10n) {
    final all = _data.alike;
    if (all.isEmpty) return const [];
    final ids = [for (final a in all) _id(a)];
    final open = _closed
        ? null
        : ids.contains(_open)
        ? _open
        : ids.first;
    return [
      FieldsHeading(
        '${l10n.fieldsLookAlikes} · ${all.length}',
        icon: TablerIcons.sparkles,
      ),
      const SizedBox(height: 8),
      for (final (i, a) in all.indexed)
        LookAlikeCard(
          key: ValueKey(ids[i]),
          data: _data,
          alike: a,
          open: ids[i] == open,
          onTap: () => setState(() {
            _closed = ids[i] == open;
            _open = ids[i];
          }),
          onMerge: (draft) => _merge(draft, alike: true),
          onNotSame: () => _notSame(a),
        ),
      const SizedBox(height: 14),
    ];
  }

  List<Widget> _allHeader(AppLocalizations l10n, Set<String>? ticked) => [
    FieldsHeading(
      ticked == null
          ? '${l10n.valuesAll} · ${_data.names.length}'
          : l10n.fieldsSelectHint,
      trailing: ticked != null
          ? FieldsLink(
              label: l10n.commonCancel,
              quiet: true,
              onTap: () => setState(() => _ticked = null),
            )
          : _data.names.length < 2
          ? null
          : FieldsLink(
              label: l10n.fieldsSelect,
              onTap: () => setState(() => _ticked = {}),
            ),
    ),
    if (ticked != null && ticked.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 10),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final n in ticked) _TickedChip(name: n, onTap: () => _tick(n)),
          ],
        ),
      ),
    _searchField(l10n),
  ];

  Widget _searchField(AppLocalizations l10n) => Container(
    height: 44,
    margin: const EdgeInsets.only(top: 4, bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: EncoreColors.border),
    ),
    child: Row(
      spacing: 10,
      children: [
        AppIcon(TablerIcons.search, size: 15, color: EncoreColors.textMuted),
        Expanded(
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            style: EncoreText.sans(size: TextSize.body),
            cursorColor: EncoreColors.amber,
            decoration: InputDecoration.collapsed(
              hintText: l10n.commonSearch,
              hintStyle: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _bar(AppLocalizations l10n, Set<String> ticked) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: EncoreColors.divider)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.browseSelectedCount(ticked.length),
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textSecondary,
              ),
            ),
          ),
          AmberButton(
            label: l10n.fieldsMergeSelected,
            height: 44,
            radius: 12,
            horizontal: 20,
            onTap: ticked.length < 2 ? null : _mergeTicked,
          ),
        ],
      ),
    ),
  );
}

/// A ticked name, taken off again by tapping it.
class _TickedChip extends StatelessWidget {
  const _TickedChip({required this.name, required this.onTap});

  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 15,
    color: EncoreColors.amber.withValues(alpha: 0.16),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 7,
        children: [
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.amber,
              ),
            ),
          ),
          const AppIcon(TablerIcons.x, size: 12, color: EncoreColors.amber),
        ],
      ),
    ),
  );
}
