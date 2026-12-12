import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../share/widgets/text_segmented.dart';
import '../../cloud/widgets/cloud_browser_parts.dart';
import '../imslp_models.dart';
import 'imslp_parts.dart';

/// The IMSLP popup's second step: what the work is, and its PDFs on three
/// tabs (full score, parts, arrangements). A page that only lists other
/// works shows those instead.
class ImslpWorkStep extends StatelessWidget {
  const ImslpWorkStep({
    required this.work,
    required this.kind,
    required this.onKind,
    required this.onFile,
    required this.onOpen,
    super.key,
  });

  final ImslpWork work;
  final ImslpFileKind kind;
  final ValueChanged<ImslpFileKind> onKind;
  final ValueChanged<ImslpFile> onFile;

  /// Opens one of the works a pointer page lists.
  final ValueChanged<ImslpHit> onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final w = work;
    if (w.files.isEmpty && w.seeAlso.isNotEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: CloudMuted(l10n.imslpSeeAlso),
          ),
          for (final h in w.seeAlso)
            ImslpRow(
              key: ValueKey(h.page),
              leading: ImslpInitials(h.composer),
              title: h.title,
              detail: imslpPersonName(h.composer),
              onTap: () => onOpen(h),
            ),
        ],
      );
    }
    const kinds = ImslpFileKind.values;
    final files = w.filesOf(kind);
    final about = [
      if (w.composer.isNotEmpty) imslpPersonName(w.composer),
      if (w.catalogue.isNotEmpty) w.catalogue,
      if (w.year.isNotEmpty) w.year,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (about.isNotEmpty)
          Text(
            about,
            style: EncoreText.sans(
              size: TextSize.footnote,
              color: EncoreColors.textTertiary,
            ),
          ),
        if (w.instrumentation.isNotEmpty || w.style.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 5,
            runSpacing: 4,
            children: [
              if (w.instrumentation.isNotEmpty) ImslpChip(w.instrumentation),
              if (w.style.isNotEmpty) ImslpChip(w.style),
            ],
          ),
        ],
        const SizedBox(height: 12),
        TextSegmented(
          options: [
            for (final k in kinds) '${_label(l10n, k)}  ${w.filesOf(k).length}',
          ],
          selected: kinds.indexOf(kind),
          onSelect: (i) => onKind(kinds[i]),
          height: 30,
        ),
        const SizedBox(height: 10),
        Expanded(
          child: files.isEmpty
              ? CloudCentered(CloudMuted(l10n.imslpNoFiles))
              : ListView.builder(
                  itemCount: files.length,
                  itemBuilder: (context, i) => ImslpFileRow(
                    key: ValueKey(files[i].index),
                    file: files[i],
                    onTap: () => onFile(files[i]),
                  ),
                ),
        ),
      ],
    );
  }

  static String _label(AppLocalizations l10n, ImslpFileKind k) => switch (k) {
    ImslpFileKind.score => l10n.imslpKindScore,
    ImslpFileKind.parts => l10n.imslpKindParts,
    ImslpFileKind.arrangement => l10n.imslpKindArrangements,
  };
}
