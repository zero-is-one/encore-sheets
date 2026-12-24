import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../practice_tools.dart';
import 'pop_out.dart';

/// Import audio: as many files as you like, or, one tap each, audio other
/// scores use.
class ImportPopOut extends StatefulWidget {
  const ImportPopOut({required this.tools, required this.close, super.key});

  final PracticeTools tools;
  final VoidCallback close;

  @override
  State<ImportPopOut> createState() => _ImportPopOutState();
}

class _ImportPopOutState extends State<ImportPopOut> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final audio = widget.tools.audio;
    final score = widget.tools.scoreId ?? 0;
    final others = [
      for (final a in audio.library.items)
        if (!a.scores.contains(score)) a,
    ];
    final q = _query.trim().toLowerCase();
    final found = [
      for (final a in others)
        if (a.name.toLowerCase().contains(q)) a,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PopOutHeader(title: l10n.audioImport, onDone: widget.close),
        _files(l10n),
        const SizedBox(height: 14),
        Text(l10n.audioFromLibrary.toUpperCase(), style: EncoreText.label()),
        const SizedBox(height: 6),
        if (others.length > 5) ...[_search(l10n), const SizedBox(height: 4)],
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              l10n.audioLibraryNone,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textTertiary,
              ),
            ),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 4.5 * 48),
            child: ListView(
              shrinkWrap: true,
              primary: false,
              padding: EdgeInsets.zero,
              children: [
                for (final a in found)
                  _LibraryRow(
                    audio: a,
                    onAdd: () => audio.addFromLibrary([a.id]),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _files(AppLocalizations l10n) => Tap(
    onTap: () {
      widget.close();
      unawaited(
        widget.tools.importAudio(fileTypeLabel: l10n.trackAudioFileType),
      );
    },
    radius: 12,
    border: Border.all(color: EncoreColors.border),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        children: [
          const AppIcon(
            TablerIcons.folder_open,
            size: 16,
            color: EncoreColors.amber,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.audioChooseFiles,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  l10n.audioChooseFilesDetail,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _search(AppLocalizations l10n) => SizedBox(
    height: 36,
    child: TextField(
      onChanged: (v) => setState(() => _query = v),
      style: EncoreText.sans(size: TextSize.footnote),
      decoration: InputDecoration(
        isDense: true,
        hintText: l10n.audioFind,
        prefixIcon: const Icon(TablerIcons.search, size: 15),
        filled: true,
        fillColor: EncoreColors.fill,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );
}

/// Audio another score uses. Tapping it puts it on this one too.
class _LibraryRow extends StatelessWidget {
  const _LibraryRow({required this.audio, required this.onAdd});

  final LibraryAudio audio;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final small = EncoreText.sans(
      size: TextSize.caption,
      color: EncoreColors.textTertiary,
    );
    return Tap(
      onTap: onAdd,
      radius: 8,
      tooltip: l10n.audioAdd(audio.name),
      child: SizedBox(
        height: 48,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              const AppIcon(
                TablerIcons.plus,
                size: 14,
                color: EncoreColors.amber,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      audio.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: TextSize.footnote),
                    ),
                    Text(l10n.audioOnScores(audio.scores.length), style: small),
                  ],
                ),
              ),
              Text(formatDuration(audio.length), style: small),
            ],
          ),
        ),
      ),
    );
  }
}
