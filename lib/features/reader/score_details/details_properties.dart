import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/values/value_vocab.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/tag_group_dot.dart';
import '../../library/tag_groups/tag_groups_dialog.dart';
import '../../library/tag_groups/tag_groups_link.dart';
import '../marks/bookmark_items.dart';
import 'details_chips.dart';
import 'details_key_field.dart';
import 'details_property_parts.dart';
import 'saved_field.dart';

/// Properties pane of the score details: quick-fact tiles (rating,
/// difficulty, duration, key), title and reference in two columns (one
/// when narrow), then composers, genres and tags as chips. Each is saved
/// to the library as it is edited. The file facts sit in the card's
/// header.
class DetailsProperties extends StatefulWidget {
  const DetailsProperties({required this.score, super.key});

  final Score score;

  @override
  State<DetailsProperties> createState() => _DetailsPropertiesState();
}

class _DetailsPropertiesState extends State<DetailsProperties> {
  /// The score as the library has it now.
  Score get _score => Library.shared.tryById(widget.score.id) ?? widget.score;

  void _save(Score Function(Score s) change) {
    final before = _score;
    final after = change(before);
    Library.shared.update(after);
    // An item and the bookmark it was made from keep the same name.
    if (after.isItem && after.title != before.title) {
      renameItemBookmark(after, after.title);
    }
    if (mounted) setState(() {});
  }

  /// '3:10' or '3' (minutes) as seconds; null if empty or unreadable.
  static int? _seconds(String v) {
    final m = RegExp(r'^\s*(\d+)(?::(\d{1,2}))?\s*$').firstMatch(v);
    if (m == null) return null;
    return int.parse(m[1]!) * 60 + int.parse(m[2] ?? '0');
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, box) => _content(box.maxWidth));

  Widget _content(double width) {
    final s = _score;
    final l10n = context.l10n;
    final wide = width >= 520;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 20,
      children: [
        DetailsGrid(
          columns: wide ? 4 : 2,
          gap: 10,
          children: [
            DetailsTile(
              label: l10n.detailsFieldRating,
              child: DetailsScale(
                value: s.rating,
                max: 5,
                onChanged: (v) => _save((s) => s.copyWith(rating: v)),
                mark: (on) => AppIcon(
                  on ? TablerIcons.star_filled : TablerIcons.star,
                  size: 15,
                  color: on ? EncoreColors.amber : EncoreColors.white(0.25),
                ),
              ),
            ),
            DetailsTile(
              label: l10n.detailsFieldDifficulty,
              child: DetailsScale(
                value: s.difficulty,
                max: 3,
                onChanged: (v) => _save((s) => s.copyWith(difficulty: v)),
                mark: (on) => Container(
                  width: 13,
                  height: 13,
                  margin: const EdgeInsets.all(1),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? EncoreColors.amber : EncoreColors.white(0.2),
                  ),
                ),
              ),
            ),
            DetailsTile(
              label: l10n.detailsFieldDuration,
              child: SavedField(
                initial: formatLength(s.lengthSeconds),
                size: 17,
                onSave: (v) => _save(
                  (s) => _seconds(v) == null
                      ? s.copyWith(clearSeconds: true)
                      : s.copyWith(seconds: _seconds(v)),
                ),
              ),
            ),
            DetailsTile(
              label: l10n.detailsFieldKey,
              child: DetailsKeyField(
                value: s.keySignature,
                onChanged: (v) => _save((s) => s.copyWith(keySignature: v)),
              ),
            ),
          ],
        ),
        DetailsGrid(
          columns: wide ? 2 : 1,
          gap: 14,
          children: [
            _text(
              l10n.detailsFieldTitle,
              s.title,
              (v) => _save(
                (s) => s.copyWith(title: v.trim().isEmpty ? s.title : v.trim()),
              ),
            ),
            _text(
              l10n.detailsFieldReference,
              s.subtitle,
              (v) => _save((s) => s.copyWith(subtitle: v.trim())),
            ),
          ],
        ),
        DetailsGrid(
          columns: wide ? 2 : 1,
          gap: 16,
          children: [
            _chips(
              ValueKind.composers,
              l10n.detailsFieldComposers,
              (v) => _save((s) => s.copyWith(composer: v.join(', '))),
              accent: true,
            ),
            _chips(
              ValueKind.genres,
              l10n.detailsFieldGenres,
              (v) => _save((s) => s.copyWith(era: v.join(', '))),
            ),
          ],
        ),
        _chips(
          ValueKind.tags,
          l10n.detailsFieldTags,
          (v) => _save((s) => s.copyWith(tags: v)),
          trailing: switch (_groupsLibrary) {
            final uid? => TagGroupsLink(
              label: l10n.tagGroupsManage,
              onTap: () => _editGroups(uid),
            ),
            null => null,
          },
        ),
      ],
    );
  }

  /// [kind]'s chips, suggesting what the library uses and, on a
  /// touchscreen, what this score probably has.
  Widget _chips(
    ValueKind kind,
    String label,
    ValueChanged<List<String>> onChanged, {
    bool accent = false,
    Widget? trailing,
  }) {
    final s = _score;
    final scores = Library.shared.scores.where((x) => !x.isItem);
    final vocab = valueVocab(scores, kind.of);
    final file = (s.file ?? '').split(RegExp(r'[/\\]')).last;
    return DetailsChips(
      label: label,
      values: kind.of(s),
      vocab: vocab,
      recentKey: kind.name,
      accent: accent,
      dotOf: kind == ValueKind.tags ? tagGroupColorOf : null,
      trailing: trailing,
      hints: valueHints(
        kind: kind,
        vocab: vocab,
        scores: scores,
        name: '${s.title} $file',
        composers: s.composers,
        picked: kind.of(s),
        exceptId: s.id,
      ),
      onChanged: onChanged,
    );
  }

  /// The library whose tag groups the Tags link edits: the one shown, if
  /// the score is in it, else the score's first library.
  String? get _groupsLibrary {
    final lib = Library.shared;
    final shown = lib.tagGroupsLibrary;
    if (shown != null &&
        (lib.hasOneLibrary || _score.libraries.contains(shown.uid))) {
      return shown.uid;
    }
    return _score.libraries
            .where((u) => lib.libraryByUid(u) != null)
            .firstOrNull ??
        shown?.uid;
  }

  /// Opens library [uid]'s tag groups, then shows the chips' new colors.
  Future<void> _editGroups(String uid) async {
    await showTagGroupsDialog(context, uid);
    if (mounted) setState(() {});
  }

  Widget _text(String label, String initial, ValueChanged<String> onSave) =>
      DetailsBoxField(
        label: label,
        child: SavedField(initial: initial, size: 14, onSave: onSave),
      );
}

/// "3:05"-style length.
String formatLength(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
