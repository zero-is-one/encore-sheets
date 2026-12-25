import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/values/value_vocab.dart';
import '../../../core/values/values_edit.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/values/values_field.dart';
import 'batch_edit_fields.dart';
import 'score_selection.dart';

/// "Edit 3 scores": the Properties fields for several scores at once
/// (composers, genres, tags, difficulty, rating). A list field
/// shows each value with how many of the scores have it ("2 of 3"): a
/// value added goes on all of them, a value taken out comes off all of
/// them, and the rest stay as each score has them. A scale whose values
/// differ shows "Mixed"; fields left alone keep each score's own value.
class BatchEditPanel extends StatefulWidget {
  const BatchEditPanel({
    required this.scores,
    required this.edits,
    required this.onSave,
    required this.onCancel,
    this.onDirty,
    super.key,
  });

  /// The selected scores, with their edits.
  final List<Score> scores;

  /// Where ratings and difficulties are kept.
  final ScoreEdits edits;
  final ValueChanged<BatchEdit> onSave;
  final VoidCallback onCancel;

  /// Told whether anything has been changed, after each change.
  final ValueChanged<bool>? onDirty;

  @override
  State<BatchEditPanel> createState() => _BatchEditPanelState();
}

class _BatchEditPanelState extends State<BatchEditPanel> {
  /// Each list field's values across the scores, as they were.
  late final Map<ValueKind, ValueCounts> _before = {
    for (final k in _kinds) k: countValues(widget.scores.map(k.of)),
  };

  /// What the library uses, worked out once: each change builds the fields
  /// again.
  late final Map<ValueKind, Map<String, int>> _vocab = {
    for (final k in _kinds)
      k: valueVocab(Library.shared.scores.where((s) => !s.isItem), k.of),
  };

  /// And as edited.
  late final Map<ValueKind, ValueCounts> _values = {..._before};

  static const _kinds = [ValueKind.composers, ValueKind.genres, ValueKind.tags];
  late final int? _rating0 = common(
    widget.scores.map((s) => widget.edits.rating(s.id)),
  );
  late final int? _difficulty0 = common(
    widget.scores.map((s) => widget.edits.difficulty(s.id)),
  );

  /// Set once tapped; null keeps each score's own value.
  int? _rating;
  int? _difficulty;

  /// [kind]'s change, or null when it wasn't changed.
  ValuesChange? _changed(ValueKind kind) {
    final c = valuesChange(
      _before[kind]!,
      _values[kind]!,
      widget.scores.length,
    );
    return isNoChange(c) ? null : c;
  }

  /// Whether anything differs from how the scores are.
  bool get _dirty =>
      _kinds.any((k) => _changed(k) != null) ||
      (_rating != null && _rating != _rating0) ||
      (_difficulty != null && _difficulty != _difficulty0);

  /// Makes [change], then tells [BatchEditPanel.onDirty].
  void _edit(VoidCallback change) {
    setState(change);
    widget.onDirty?.call(_dirty);
  }

  void _save() => widget.onSave(
    BatchEdit(
      composers: _changed(ValueKind.composers),
      genres: _changed(ValueKind.genres),
      tags: _changed(ValueKind.tags),
      rating: _rating,
      difficulty: _difficulty,
    ),
  );

  /// [kind]'s row: its values, suggesting what the library uses.
  Widget _list(ValueKind kind, IconData icon, String label) {
    return BatchField(
      icon: icon,
      label: label,
      child: ValuesField(
        label: label,
        counts: _values[kind]!,
        of: widget.scores.length,
        vocab: _vocab[kind]!,
        recentKey: kind.name,
        splitCommas: kind.commaJoined,
        accent: kind == ValueKind.composers,
        onChanged: (v) => _edit(() => _values[kind] = v),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final n = widget.scores.length;
    final maxHeight = MediaQuery.sizeOf(context).height - 48;
    final width = math.min(460.0, MediaQuery.sizeOf(context).width - 32);
    return FrostedPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      borderColor: EncoreColors.border,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: math.max(200, maxHeight)),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.browseBatchEditTitle(n),
                style: EncoreText.serif(size: TextSize.headline),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.browseBatchEditIntro,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              _list(
                ValueKind.composers,
                TablerIcons.feather,
                l10n.detailsFieldComposers,
              ),
              _list(
                ValueKind.genres,
                TablerIcons.masks_theater,
                l10n.detailsFieldGenres,
              ),
              _list(ValueKind.tags, TablerIcons.tags, l10n.detailsFieldTags),
              BatchField(
                icon: TablerIcons.circle_half,
                label: l10n.browseFieldDifficulty,
                child: BatchScale(
                  value: _difficulty ?? _difficulty0 ?? 0,
                  max: 5,
                  mixed: _difficulty == null && _difficulty0 == null,
                  onChanged: (v) => _edit(() => _difficulty = v),
                  mark: (on) => Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on ? EncoreColors.amber : EncoreColors.fillStrong,
                    ),
                  ),
                ),
              ),
              BatchField(
                icon: TablerIcons.star,
                label: l10n.browseFieldRating,
                child: BatchScale(
                  value: _rating ?? _rating0 ?? 0,
                  max: 5,
                  mixed: _rating == null && _rating0 == null,
                  onChanged: (v) => _edit(() => _rating = v),
                  mark: (on) => AppIcon(
                    on ? TablerIcons.star_filled : TablerIcons.star,
                    size: 14,
                    color: on ? EncoreColors.amber : EncoreColors.iconFaint,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: 10,
                children: [
                  SoftButton(
                    label: l10n.commonCancel,
                    height: 40,
                    radius: 12,
                    fontSize: 13,
                    onTap: widget.onCancel,
                  ),
                  AmberButton(
                    label: l10n.commonSave,
                    height: 40,
                    radius: 12,
                    fontSize: 13,
                    horizontal: 20,
                    onTap: _save,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
