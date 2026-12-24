import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../other_app.dart';

/// What an import brought in, and what it left out.
class OtherAppResultView extends StatelessWidget {
  const OtherAppResultView({
    required this.scores,
    required this.setlists,
    required this.onClose,
    this.result,
    this.missingFiles = 0,
    super.key,
  });

  final int scores;
  final int setlists;

  /// The real import's result (null: stand-in figures).
  final OtherAppResult? result;

  /// Stand-in figures' missing files.
  final int missingFiles;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = result;
    final lines = [
      if (r == null && missingFiles > 0) l10n.importOtherMissing(missingFiles),
      if (r != null) ...[
        if (r.cancelled) l10n.importOtherStopped,
        if (r.addedTo > 0)
          l10n.importOtherAddedToExisting(r.addedTo)
        else if (r.duplicates > 0)
          l10n.importOtherDuplicatesJoined(r.duplicates),
        if (r.missing > 0) l10n.importOtherNoFiles(r.missing),
        for (final MapEntry(:key, :value) in r.notes.entries)
          _note(l10n, key, value),
      ],
    ];
    final muted = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textTertiary,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            const AppIcon(
              TablerIcons.circle_check,
              size: 22,
              color: EncoreColors.emerald,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    l10n.importOtherDone(scores, setlists),
                    style: EncoreText.sans(
                      size: TextSize.body,
                      weight: FontWeight.w600,
                    ),
                  ),
                  for (final line in lines) Text(line, style: muted),
                ],
              ),
            ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AmberButton(
            label: l10n.importOtherShowLibrary,
            height: 38,
            radius: 10,
            fontSize: 13,
            horizontal: 16,
            onTap: onClose,
          ),
        ),
      ],
    );
  }
}

String _note(AppLocalizations l10n, OtherAppNote n, int count) => switch (n) {
  OtherAppNote.orphanMarks => l10n.importOtherNoteOrphanMarks(count),
  OtherAppNote.reflowedMarks => l10n.importOtherNoteReflowedMarks(count),
  OtherAppNote.unknownStamps => l10n.importOtherNoteUnknownStamps(count),
  OtherAppNote.unreadMarks => l10n.importOtherNoteUnreadMarks(count),
  OtherAppNote.midi => l10n.importOtherNoteMidi(count),
  OtherAppNote.notes => l10n.importOtherNoteNotes(count),
  OtherAppNote.extraAudio => l10n.importOtherNoteExtraAudio(count),
  OtherAppNote.unreadFiles => l10n.importOtherNoteUnreadFiles(count),
  OtherAppNote.locked => l10n.importOtherNoteLocked(count),
  OtherAppNote.otherFiles => l10n.importOtherNoteOtherFiles(count),
  OtherAppNote.damaged => l10n.importOtherNoteDamaged,
  OtherAppNote.markedPages => l10n.importOtherNoteMarkedPages(count),
  OtherAppNote.notInLibrary => l10n.importOtherNoteNotInLibrary(count),
  OtherAppNote.pagesDiffer => l10n.importOtherNotePagesDiffer(count),
  OtherAppNote.setlistsLater => l10n.importOtherNoteSetlistsLater,
};
