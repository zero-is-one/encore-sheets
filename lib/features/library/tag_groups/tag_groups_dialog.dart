import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/models/tag_group.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/theme/tag_group_colors.dart';
import '../../../core/values/value_vocab.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/values/values_field.dart' show touchFirst;
import '../library_actions.dart';
import 'tag_chip.dart';
import 'tag_group_cards.dart';
import 'tag_group_edit_dialog.dart';

/// Opens the tag groups of library [libraryUid]: its tags not in a group,
/// and a card per group, to sort tags into by dragging (or tapping a tag,
/// then a group).
Future<void> showTagGroupsDialog(BuildContext context, String libraryUid) =>
    showDialog<void>(
      context: context,
      barrierColor: const Color(0x99000000),
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900, maxHeight: 700),
          child: FrostedPanel(
            padding: EdgeInsets.zero,
            child: TagGroupsPanel(libraryUid: libraryUid),
          ),
        ),
      ),
    );

/// The tag groups editor for library [libraryUid] (see
/// [showTagGroupsDialog]).
class TagGroupsPanel extends StatefulWidget {
  const TagGroupsPanel({required this.libraryUid, this.touch, super.key});

  final String libraryUid;

  /// Touch (tap to pick, long press to drag) rather than mouse: by
  /// platform when null.
  final bool? touch;

  @override
  State<TagGroupsPanel> createState() => _TagGroupsPanelState();
}

class _TagGroupsPanelState extends State<TagGroupsPanel> {
  /// The tag picked by tapping, waiting for a group to be tapped.
  String? _picked;

  Library get _lib => Library.shared;
  String get _uid => widget.libraryUid;

  void _move(String tag, String? groupUid) {
    _lib.moveTag(_uid, tag, groupUid);
    setState(() => _picked = null);
  }

  void _pick(String tag) =>
      setState(() => _picked = _picked == tag ? null : tag);

  Future<void> _newGroup({String? withTag}) async {
    final tag = withTag ?? _picked;
    final groups = _lib.tagGroupsOf(_uid);
    final used = {for (final g in groups) g.color % tagGroupColors.length};
    final look = await askTagGroup(
      context,
      isNew: true,
      color:
          [
            for (var i = 0; i < tagGroupColors.length; i++)
              if (!used.contains(i)) i,
          ].firstOrNull ??
          groups.length,
    );
    if (look == null || !mounted) return;
    _lib.addTagGroup(_uid, look.name, color: look.color, tags: [?tag]);
    setState(() => _picked = null);
  }

  Future<void> _act(TagGroup g, TagGroupAction action) async {
    final l10n = context.l10n;
    switch (action) {
      case TagGroupAction.edit:
        final look = await askTagGroup(
          context,
          isNew: false,
          name: g.name,
          color: g.color,
        );
        if (look == null) return;
        _lib.editTagGroup(_uid, g.uid, name: look.name, color: look.color);
      case TagGroupAction.delete:
        final ok = await confirmDestructive(
          context,
          title: l10n.tagGroupsDeleteTitle(g.name),
          body: l10n.tagGroupsDeleteBody,
          action: l10n.commonDelete,
        );
        if (ok) _lib.deleteTagGroup(_uid, g.uid);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _lib,
    builder: (context, _) {
      final library = _lib.libraryByUid(_uid);
      if (library == null) return const SizedBox.shrink();
      final touch = widget.touch ?? touchFirst(context);
      // Every tag the library's scores use, with how many use it.
      final vocab = valueVocab(_lib.scoresInLibrary(_uid), (s) => s.tags);
      final names = vocab.keys.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      final groups = library.tagGroups;
      if (_picked != null && !vocab.containsKey(_picked)) _picked = null;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(libraryName(context.l10n, library), vocab.length, groups),
          _hint(touch),
          Divider(height: 1, color: EncoreColors.white(0.06)),
          Flexible(
            child: vocab.isEmpty
                ? _noTags()
                : _body(names, vocab, groups, touch),
          ),
        ],
      );
    },
  );

  Widget _header(String library, int tags, List<TagGroup> groups) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 10, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(l10n.tagGroupsTitle, style: EncoreText.serif(size: 21)),
                Text(
                  [
                    library,
                    l10n.tagGroupsTagCount(tags),
                    l10n.tagGroupsGroupCount(groups.length),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: 12.5,
                    color: EncoreColors.white(0.5),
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

  Widget _hint(bool touch) {
    final l10n = context.l10n;
    final picked = _picked;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              picked != null
                  ? l10n.tagGroupsPicked(picked)
                  : touch
                  ? l10n.tagGroupsHintTap
                  : l10n.tagGroupsHintDrag,
              style: EncoreText.sans(
                size: 12.5,
                color: picked != null
                    ? EncoreColors.amber
                    : EncoreColors.white(0.6),
              ),
            ),
          ),
          if (picked != null)
            TextButton(
              onPressed: () => setState(() => _picked = null),
              child: Text(l10n.commonCancel, style: EncoreText.sans(size: 13)),
            ),
        ],
      ),
    );
  }

  Widget _noTags() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 32, 20, 40),
    child: Text(
      context.l10n.tagGroupsNoTags,
      textAlign: TextAlign.center,
      style: EncoreText.sans(size: 14, color: EncoreColors.white(0.55)),
    ),
  );

  Widget _body(
    List<String> names,
    Map<String, int> vocab,
    List<TagGroup> groups,
    bool touch,
  ) {
    TagChip chip(String t, TagGroup? g) => TagChip(
      key: ValueKey('tag:$t'),
      tag: t,
      count: vocab[t] ?? 0,
      color: g == null ? null : tagGroupColor(g.color),
      picked: _picked == t,
      touch: touch,
      onTap: () => _pick(t),
    );
    final loose = [
      for (final t in names)
        if (!groups.any((g) => g.has(t))) chip(t, null),
    ];
    final picking = _picked != null;
    final l10n = context.l10n;
    final cards = [
      for (final g in groups)
        TagGroupCard(
          key: ValueKey('group:${g.uid}'),
          group: g,
          tags: [
            for (final t in names)
              if (g.has(t)) chip(t, g),
          ],
          emptyText: touch ? l10n.tagGroupsTapHere : l10n.tagGroupsDropHere,
          onDrop: (t) => _move(t, g.uid),
          onTap: picking ? () => _move(_picked!, g.uid) : null,
          onAction: (a) => _act(g, a),
        ),
      NewTagGroupCard(
        onTap: _newGroup,
        onDrop: (t) => _newGroup(withTag: t),
      ),
    ];
    final loosePane = _LoosePane(
      chips: loose,
      highlighted: picking,
      onDrop: (t) => _move(t, null),
      onTap: picking ? () => _move(_picked!, null) : null,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 640;
        Widget grid(double width) {
          const gap = 12.0;
          final cols = ((width + gap) / (280 + gap)).floor().clamp(1, 4);
          final w = (width - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [for (final c in cards) SizedBox(width: w, child: c)],
          );
        }

        if (!wide) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [loosePane, grid(box.maxWidth - 28)],
            ),
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 260,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: loosePane,
              ),
            ),
            VerticalDivider(width: 1, color: EncoreColors.white(0.06)),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: grid(box.maxWidth - 261 - 28),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The tags in no group. Dropping a tag here takes it out of its group.
class _LoosePane extends StatelessWidget {
  const _LoosePane({
    required this.chips,
    required this.highlighted,
    required this.onDrop,
    this.onTap,
  });

  final List<Widget> chips;

  /// A tag is picked: this is somewhere it can go.
  final bool highlighted;
  final ValueChanged<String> onDrop;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TagDropZone(
      onDrop: onDrop,
      onTap: onTap,
      builder: (hovering) => AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: hovering
              ? EncoreColors.amber.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hovering || highlighted
                ? EncoreColors.amber.withValues(alpha: 0.5)
                : Colors.transparent,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              l10n.tagGroupsLoose.toUpperCase(),
              style: EncoreText.label(color: EncoreColors.white(0.45)),
            ),
            Text(
              l10n.tagGroupsLooseHint,
              style: EncoreText.sans(size: 12, color: EncoreColors.white(0.45)),
            ),
            const SizedBox(height: 4),
            if (chips.isEmpty)
              Text(
                l10n.tagGroupsAllGrouped,
                style: EncoreText.sans(
                  size: 12.5,
                  color: EncoreColors.white(0.4),
                ),
              )
            else
              Wrap(spacing: 6, runSpacing: 6, children: chips),
          ],
        ),
      ),
    );
  }
}
