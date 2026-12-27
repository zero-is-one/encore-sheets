import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/values/look_alikes.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'field_data.dart';
import 'merge_choice.dart';

/// Names of a field that are probably one. [open], it asks which are and
/// which name to keep: Merge, or Not the same.
class LookAlikeCard extends StatefulWidget {
  const LookAlikeCard({
    required this.data,
    required this.alike,
    required this.open,
    required this.onTap,
    required this.onMerge,
    required this.onNotSame,
    super.key,
  });

  final FieldData data;
  final LookAlikes alike;
  final bool open;

  /// The title line, to open or close it.
  final VoidCallback onTap;
  final ValueChanged<MergeDraft> onMerge;
  final VoidCallback onNotSame;

  @override
  State<LookAlikeCard> createState() => _LookAlikeCardState();
}

class _LookAlikeCardState extends State<LookAlikeCard> {
  late final _draft = MergeDraft(widget.alike.values);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: EncoreColors.fillFaint,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: EncoreColors.sky.withValues(alpha: 0.35)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(),
        if (widget.open)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: _question(context.l10n),
          ),
      ],
    ),
  );

  Widget _title() => Semantics(
    expanded: widget.open,
    child: Tap(
      onTap: widget.onTap,
      radius: 14,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              child: Text(
                widget.alike.values.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.body,
                  weight: FontWeight.w500,
                ),
              ),
            ),
            AppIcon(
              widget.open ? TablerIcons.chevron_up : TablerIcons.chevron_down,
              size: 16,
              color: EncoreColors.textMuted,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _question(AppLocalizations l10n) {
    final alike = widget.alike;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          [
            alike.sameSurname ? l10n.fieldsWhySurname : l10n.fieldsWhySpelling,
            if (alike.others.isNotEmpty)
              l10n.fieldsCouldBe(alike.others.map((o) => '“$o”').join(', ')),
          ].join(' '),
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ),
        ),
        const SizedBox(height: 6),
        MergeChoice(
          data: widget.data,
          draft: _draft,
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AmberButton(
              label: l10n.categoriesMerge,
              height: 44,
              radius: 12,
              horizontal: 20,
              onTap: _draft.ready(widget.data.kind)
                  ? () => widget.onMerge(_draft)
                  : null,
            ),
            SoftButton(
              label: l10n.fieldsNotSame,
              height: 44,
              radius: 12,
              onTap: widget.onNotSame,
            ),
          ],
        ),
      ],
    );
  }
}
