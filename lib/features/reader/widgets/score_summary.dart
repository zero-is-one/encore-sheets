import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Top of the reader's title dropdown: title, composer and catalogue, page
/// count, and an edit button at the right that opens the score's details
/// ([onEdit]). In a setlist ([compact]) the era and tags join the page
/// count on one line; otherwise they show as chips below.
class ScoreSummary extends StatelessWidget {
  const ScoreSummary({
    required this.score,
    required this.onEdit,
    this.compact = false,
    super.key,
  });

  final Score score;
  final VoidCallback onEdit;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = score;
    final l10n = context.l10n;
    final tags = [s.era, ...s.tags].where((t) => t.isNotEmpty).toList();
    final pages = l10n.scoreMenuPages(s.pages);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(s.title, style: EncoreText.serif(size: 20)),
                  Text(
                    [
                      s.composer,
                      s.subtitle,
                    ].where((t) => t.isNotEmpty).join(' · '),
                    style: EncoreText.sans(
                      size: 12.5,
                      color: EncoreColors.white(0.62),
                    ),
                  ),
                  Text(
                    compact ? [pages, ...tags].join(' · ') : pages,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: 11.5,
                      color: EncoreColors.white(0.55),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            EditDetailsButton(onTap: onEdit),
          ],
        ),
        if (!compact && tags.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final t in tags) _Chip(t)],
          ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.07),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      label,
      style: EncoreText.sans(size: 11.5, color: EncoreColors.white(0.75)),
    ),
  );
}

/// Round amber pencil button that opens the score's details to edit them.
class EditDetailsButton extends StatelessWidget {
  const EditDetailsButton({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: context.l10n.browseEditDetails,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 44,
        child: Tap(
          onTap: onTap,
          radius: 22,
          color: EncoreColors.amber.withValues(alpha: 0.12),
          child: const Center(
            child: AppIcon(
              TablerIcons.pencil,
              size: 17,
              color: EncoreColors.amber,
            ),
          ),
        ),
      ),
    );
  }
}
