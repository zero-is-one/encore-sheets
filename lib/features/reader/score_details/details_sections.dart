import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/library_actions.dart';
import '../widgets/score_menus.dart';

/// Setlists pane: every setlist, checked when it contains the score; tap
/// one to add the score to it (at the end) or take it out. Under them,
/// New setlist with this makes one holding the score and gives it to
/// [onCreated] (the reader opens it in the setlist editor).
class DetailsSetlists extends StatelessWidget {
  const DetailsSetlists({required this.score, this.onCreated, super.key});

  final Score score;
  final ValueChanged<Setlist>? onCreated;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Library.shared,
      builder: (context, _) => _rows(context.l10n),
    );
  }

  String _position(AppLocalizations l10n, Setlist l) {
    final at = l.placeOf(l.scoreIds.indexOf(score.id));
    return l10n.detailsSetlistPosition(at.number, at.of, l.meta);
  }

  Widget _rows(AppLocalizations l10n) {
    final library = Library.shared;
    return Column(
      children: [
        if (library.visibleSetlists.isEmpty)
          DetailsEmpty(
            icon: TablerIcons.playlist,
            title: l10n.detailsNoSetlists,
            body: l10n.detailsNoSetlistsMakeOne,
          ),
        for (final l in library.visibleSetlists)
          _CheckRow(
            onTap: () => l.scoreIds.contains(score.id)
                ? library.removeFromSetlist(l.id, score.id)
                : library.addToSetlist(l.id, [score.id]),
            icon: TablerIcons.playlist,
            title: l.name,
            subtitle: l.scoreIds.contains(score.id)
                ? _position(l10n, l)
                : l10n.detailsSetlistSummary(l.count, l.meta),
            checked: l.scoreIds.contains(score.id),
          ),
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(
            width: 280,
            child: NewSetlistWithThisButton(
              onTap: () {
                final saved = newSetlistWith([score.id], l10n);
                onCreated?.call(saved);
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Libraries pane: every library, checked when the score is in it; tap one
/// to put the score in it or take it out. The tab shows only while there
/// is more than one library.
class DetailsLibraries extends StatelessWidget {
  const DetailsLibraries({required this.score, super.key});

  final Score score;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Library.shared,
      builder: (context, _) => _rows(context.l10n),
    );
  }

  Widget _rows(AppLocalizations l10n) {
    final library = Library.shared;
    final ids = library.tryById(score.id)?.libraries ?? score.libraries;
    return Column(
      children: [
        for (final l in library.libraries)
          _CheckRow(
            onTap: () => library.setScoresInLibrary(
              [score.id],
              l.uid,
              on: !ids.contains(l.uid),
            ),
            icon: TablerIcons.books,
            title: libraryName(l10n, l),
            checked: ids.contains(l.uid),
          ),
      ],
    );
  }
}

/// Placeholder pane for sections that aren't built yet.
class DetailsEmpty extends StatelessWidget {
  const DetailsEmpty({
    required this.icon,
    required this.title,
    required this.body,
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          AppIcon(icon, size: 28, color: EncoreColors.iconFaint),
          const SizedBox(height: 14),
          Text(
            title,
            style: EncoreText.sans(
              size: TextSize.subhead,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 300,
            child: Text(
              body,
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.onTap,
    required this.icon,
    required this.title,
    required this.checked,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tap(onTap: onTap, child: _row());
  }

  Widget _row() {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: EncoreColors.divider)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: AppIcon(icon, size: 13, color: EncoreColors.textTertiary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: EncoreText.sans(size: TextSize.callout)),
                if (subtitle case final subtitle?)
                  Text(
                    subtitle,
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          AppIcon(
            checked ? TablerIcons.circle_check_filled : TablerIcons.circle,
            size: 16,
            color: checked ? EncoreColors.amber : EncoreColors.iconFaint,
          ),
        ],
      ),
    );
  }
}
