import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/relative_time.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/widgets/library_options.dart';

/// Popover listing setlists, then libraries, with membership checks for
/// the given scores. [except] (the setlist the scores come from) isn't
/// listed, and [libraries] false leaves the libraries out. The lists
/// scroll when there are more than fit.
class AddToSetlistMenu extends StatelessWidget {
  const AddToSetlistMenu({
    required this.scoreIds,
    required this.onDone,
    this.onCreated,
    this.except,
    this.libraries = true,
    super.key,
  });

  final List<int> scoreIds;
  final VoidCallback onDone;

  /// New setlist with this: given the saved setlist, after [onDone]. The
  /// reader opens it in the setlist editor.
  final ValueChanged<Setlist>? onCreated;
  final String? except;
  final bool libraries;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final what = scoreIds.length == 1
        ? Library.shared.tryById(scoreIds.first)?.title ?? ''
        : l10n.commonScoreCount(scoreIds.length);
    return ListenableBuilder(
      listenable: Library.shared,
      builder: (context, _) => _panel(l10n, what),
    );
  }

  Widget _panel(AppLocalizations l10n, String what) {
    return FrostedPanel(
      width: 280,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.scoreMenuAddToSetlistHeading,
                  style: EncoreText.label(),
                ),
                const SizedBox(height: 2),
                Text(
                  what,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final l in Library.shared.visibleSetlists)
                    if (l.id != except)
                      _SetlistOption(setlist: l, scoreIds: scoreIds),
                  const SizedBox(height: 4),
                  NewSetlistWithThisButton(
                    onTap: () {
                      final saved = newSetlistWith(scoreIds, l10n);
                      onDone();
                      onCreated?.call(saved);
                    },
                  ),
                  if (libraries) ScoreLibraryOptions(scoreIds: scoreIds),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Saves a new setlist holding [scoreIds], named after the score when
/// there is one ("New setlist" in [l10n]'s language when there are more),
/// and returns it.
Setlist newSetlistWith(List<int> scoreIds, AppLocalizations l10n) =>
    Library.shared.saveSetlist(
      Setlist(
        id: 'new',
        name: scoreIds.length == 1
            ? scoreById(scoreIds.first).title
            : l10n.setlistNew,
        meta: 'Setlist',
        scoreIds: scoreIds,
      ),
    );

/// The dashed "+ New setlist with this" button.
class NewSetlistWithThisButton extends StatelessWidget {
  const NewSetlistWithThisButton({required this.onTap, super.key});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: DashedBox(
        radius: 12,
        child: Tap(
          onTap: onTap,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(
                  TablerIcons.plus,
                  size: 12,
                  color: EncoreColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    context.l10n.scoreMenuNewSetlistWithThis,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SetlistOption extends StatelessWidget {
  const _SetlistOption({required this.setlist, required this.scoreIds});

  final Setlist setlist;
  final List<int> scoreIds;

  @override
  Widget build(BuildContext context) {
    final all = scoreIds.every(setlist.scoreIds.contains);
    final some = !all && scoreIds.any(setlist.scoreIds.contains);
    return Tap(
      onTap: () {
        final library = Library.shared;
        if (all) {
          for (final id in scoreIds) {
            library.removeFromSetlist(setlist.id, id);
          }
        } else {
          library.addToSetlist(setlist.id, scoreIds);
        }
      },
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: setlist.active
                    ? EncoreColors.amber
                    : EncoreColors.fillRaised,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: AppIcon(
                  TablerIcons.playlist,
                  size: 11,
                  color: setlist.active
                      ? EncoreColors.ink
                      : EncoreColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    setlist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(size: TextSize.callout),
                  ),
                  Text(
                    context.l10n.scoreMenuSetlistMetaPlayed(
                      setlist.scoreIds.length,
                      relativeTime(context.l10n, setlist.playedAt),
                    ),
                    style: EncoreText.sans(
                      size: TextSize.caption,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: all
                    ? EncoreColors.amber
                    : some
                    ? EncoreColors.amber.withValues(alpha: 0.3)
                    : Colors.transparent,
                border: all || some
                    ? null
                    : Border.all(color: EncoreColors.iconFaint),
              ),
              child: all || some
                  ? Center(
                      child: AppIcon(
                        all ? TablerIcons.check : TablerIcons.minus,
                        size: 10,
                        color: all ? EncoreColors.ink : EncoreColors.amber,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
