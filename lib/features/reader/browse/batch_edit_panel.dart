import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'batch_edit_fields.dart';
import 'score_selection.dart';

/// "Edit 3 scores": the Properties fields for several scores at once
/// (composer, era, tags, difficulty, rating). A field whose values differ
/// shows "Mixed"; fields left alone keep each score's own value. Tags are
/// appended to each score's tags, or replace them.
class BatchEditPanel extends StatefulWidget {
  const BatchEditPanel({
    required this.scores,
    required this.edits,
    required this.onSave,
    required this.onCancel,
    super.key,
  });

  /// The selected scores, with their edits.
  final List<Score> scores;

  /// Where ratings and difficulties are kept.
  final ScoreEdits edits;
  final ValueChanged<BatchEdit> onSave;
  final VoidCallback onCancel;

  @override
  State<BatchEditPanel> createState() => _BatchEditPanelState();
}

class _BatchEditPanelState extends State<BatchEditPanel> {
  late final String? _composer = common(widget.scores.map((s) => s.composer));
  late final String? _era = common(widget.scores.map((s) => s.era));
  late final String? _tags = common(
    widget.scores.map((s) => s.tags.join(', ')),
  );
  late final int? _rating0 = common(
    widget.scores.map((s) => widget.edits.rating(s.id)),
  );
  late final int? _difficulty0 = common(
    widget.scores.map((s) => widget.edits.difficulty(s.id)),
  );

  late final _composerText = TextEditingController(text: _composer ?? '');
  late final _eraText = TextEditingController(text: _era ?? '');
  final _tagsText = TextEditingController();
  bool _append = true;

  /// Set once tapped; null keeps each score's own value.
  int? _rating;
  int? _difficulty;

  @override
  void dispose() {
    _composerText.dispose();
    _eraText.dispose();
    _tagsText.dispose();
    super.dispose();
  }

  /// The field's new value, or null when it wasn't changed.
  String? _changed(TextEditingController c, String? initial) {
    final v = c.text.trim();
    return v == (initial ?? '') || v.isEmpty ? null : v;
  }

  void _save() {
    final tags = [
      for (final t in _tagsText.text.split(','))
        if (t.trim().isNotEmpty) t.trim(),
    ];
    widget.onSave(
      BatchEdit(
        composer: _changed(_composerText, _composer),
        era: _changed(_eraText, _era),
        tags: tags.isEmpty ? null : tags,
        appendTags: _append,
        rating: _rating,
        difficulty: _difficulty,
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
      borderColor: EncoreColors.white(0.14),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: math.max(200, maxHeight)),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.browseBatchEditTitle(n),
                style: EncoreText.serif(size: 22),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.browseBatchEditIntro,
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.5),
                ),
              ),
              const SizedBox(height: 12),
              BatchField(
                icon: TablerIcons.feather,
                label: l10n.browseFieldComposer,
                child: BatchTextField(
                  controller: _composerText,
                  mixed: _composer == null,
                ),
              ),
              BatchField(
                icon: TablerIcons.masks_theater,
                label: l10n.browseFieldEra,
                child: BatchTextField(
                  controller: _eraText,
                  mixed: _era == null,
                ),
              ),
              BatchField(
                icon: TablerIcons.tags,
                label: l10n.browseFieldTags,
                trailing: AppendToggle(
                  append: _append,
                  onChanged: (v) => setState(() => _append = v),
                ),
                child: BatchTextField(
                  controller: _tagsText,
                  mixed: !_append && _tags == null,
                  hint: _append
                      ? l10n.browseTagsToAdd
                      : (_tags == null || _tags.isEmpty
                            ? l10n.commonAdd
                            : _tags),
                ),
              ),
              BatchField(
                icon: TablerIcons.circle_half,
                label: l10n.browseFieldDifficulty,
                child: BatchScale(
                  value: _difficulty ?? _difficulty0 ?? 0,
                  max: 3,
                  mixed: _difficulty == null && _difficulty0 == null,
                  onChanged: (v) => setState(() => _difficulty = v),
                  mark: (on) => Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on ? EncoreColors.amber : EncoreColors.white(0.2),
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
                  onChanged: (v) => setState(() => _rating = v),
                  mark: (on) => AppIcon(
                    on ? TablerIcons.star_filled : TablerIcons.star,
                    size: 14,
                    color: on ? EncoreColors.amber : EncoreColors.white(0.25),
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
