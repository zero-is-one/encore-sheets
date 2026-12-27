import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/values/value_vocab.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../browse/filters/edit_fields.dart';
import 'details_categories.dart';
import 'details_chips.dart';
import 'details_key_field.dart';
import 'details_property_parts.dart';
import 'saved_field.dart';

/// Properties pane of the score details: quick-fact tiles (rating,
/// difficulty, duration, key), then composers, genres and tags as chips
/// (the title is edited in the card's header), then a field
/// per category of the score's library. Each is saved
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
  Score get _score => Library.shared.tryById(_id) ?? widget.score;

  /// Kept for an Undo tapped after the popup has closed.
  late final int _id = widget.score.id;

  void _save(Score Function(Score s) change) {
    if (!mounted && Library.shared.tryById(_id) == null) return;
    Library.shared.update(change(_score));
    if (mounted) setState(() {});
  }

  /// '3:10', '3' (minutes) or '1:05:00' as seconds; null if unreadable.
  static int? _seconds(String v) {
    final m = RegExp(r'^(?:(\d{1,3}):(?=\d+:))?(\d{1,4})(?::(\d{1,2}))?$')
        .firstMatch(v.trim());
    if (m == null) return null;
    int part(int i) => int.parse(m[i] ?? '0');
    return part(1) * 3600 + part(2) * 60 + part(3);
  }

  /// Emptied, the duration goes; one that can't be read keeps what it was,
  /// which the field shows again.
  void _saveSeconds(String v) {
    final seconds = _seconds(v);
    if (v.trim().isEmpty) {
      _save((s) => s.copyWith(clearSeconds: true));
    } else if (seconds != null) {
      _save((s) => s.copyWith(seconds: seconds));
    } else if (mounted) {
      setState(() {});
    }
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
      spacing: 12,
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
                  color: on ? EncoreColors.amber : EncoreColors.iconFaint,
                ),
              ),
            ),
            DetailsTile(
              label: l10n.detailsFieldDifficulty,
              child: DetailsScale(
                value: s.difficulty,
                max: 5,
                onChanged: (v) => _save((s) => s.copyWith(difficulty: v)),
                mark: (on) => Container(
                  width: 13,
                  height: 13,
                  margin: const EdgeInsets.all(1),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? EncoreColors.amber : EncoreColors.fillStrong,
                  ),
                ),
              ),
            ),
            DetailsTile(
              label: l10n.detailsFieldDuration,
              child: SavedField(
                initial: switch (s.seconds) {
                  final seconds? => formatLength(seconds),
                  null => '',
                },
                size: 17,
                onSave: _saveSeconds,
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
          gap: 12,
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
        ),
        if (_categoriesLibrary case final uid?)
          ListenableBuilder(
            listenable: Library.shared,
            builder: (context, _) => DetailsCategories(
              score: _score,
              libraryUid: uid,
              onSave: _save,
            ),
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
  }) {
    final s = _score;
    final scores = Library.shared.scores.where((x) => !x.isItem);
    final vocab = valueVocab(scores, kind.of);
    final library = _categoriesLibrary;
    final file = (s.file ?? '').split(RegExp(r'[/\\]')).last;
    return DetailsChips(
      label: label,
      values: kind.of(s),
      vocab: vocab,
      recentKey: kind.name,
      splitCommas: kind.commaJoined,
      accent: accent,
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
      now: () => switch (Library.shared.tryById(s.id)) {
        final now? => kind.of(now),
        null => null,
      },
      onEdit: library == null
          ? null
          : () => unawaited(openFields(context, library, field: kind)),
    );
  }

  /// The library whose categories the score picks from: the one shown,
  /// if the score is in it, else the score's first library.
  String? get _categoriesLibrary {
    final lib = Library.shared;
    final shown = lib.categoriesLibrary;
    if (shown != null &&
        (lib.hasOneLibrary || lib.showsIn(_score, shown.uid))) {
      return shown.uid;
    }
    return _score.libraries
            .where((u) => lib.libraryByUid(u) != null)
            .firstOrNull ??
        shown?.uid;
  }
}

/// "3:05"-style length.
String formatLength(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
