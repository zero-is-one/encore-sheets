import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/models/setlist.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../library_actions.dart';

/// The libraries, each with a check for whether scores [scoreIds] are in
/// it (a dash when only some are). Tapping one puts them all in it or
/// takes them all out. Nothing shows while there is only one library.
class ScoreLibraryOptions extends StatelessWidget {
  const ScoreLibraryOptions({required this.scoreIds, super.key});

  final List<int> scoreIds;

  @override
  Widget build(BuildContext context) {
    final library = Library.shared;
    if (library.hasOneLibrary) return const SizedBox.shrink();
    final scores = [for (final id in scoreIds) ?library.tryById(id)];
    return _Section(
      children: [
        for (final l in library.libraries)
          () {
            final count = scores.where((s) => s.libraries.contains(l.uid));
            final all = count.length == scores.length;
            return _OptionRow(
              name: libraryName(context.l10n, l),
              mark: all
                  ? _Mark.on
                  : count.isEmpty
                  ? _Mark.off
                  : _Mark.some,
              onTap: () =>
                  library.setScoresInLibrary(scoreIds, l.uid, on: !all),
            );
          }(),
      ],
    );
  }
}

/// The library setlist [setlist] (and its folder) belongs to, with All
/// Libraries for none. Nothing shows while there is only one library.
class SetlistLibraryOptions extends StatelessWidget {
  const SetlistLibraryOptions({required this.setlist, super.key});

  final Setlist setlist;

  @override
  Widget build(BuildContext context) {
    final library = Library.shared;
    if (library.hasOneLibrary) return const SizedBox.shrink();
    final here = library.setlistById(setlist.id)?.library ?? setlist.library;
    Widget option(String uid, String name) => _OptionRow(
      name: name,
      mark: here == uid ? _Mark.on : _Mark.off,
      round: true,
      onTap: () => library.moveSetlistToLibrary(setlist.id, uid),
    );
    return _Section(
      children: [
        option('', context.l10n.libraryAll),
        for (final l in library.libraries)
          option(l.uid, libraryName(context.l10n, l)),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 4),
        child: Text(
          context.l10n.libraryHeading,
          style: EncoreText.label(color: EncoreColors.white(0.45)),
        ),
      ),
      ...children,
    ],
  );
}

enum _Mark { on, off, some }

/// One library in a list of choices: its name and a check.
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.name,
    required this.mark,
    required this.onTap,
    this.round = false,
  });

  final String name;
  final _Mark mark;
  final VoidCallback onTap;

  /// A single choice (a setlist's library) rather than a check.
  final bool round;

  @override
  Widget build(BuildContext context) {
    final on = mark != _Mark.off;
    return Tap(
      onTap: onTap,
      radius: 10,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            AppIcon(
              TablerIcons.books,
              size: 13,
              color: EncoreColors.white(0.6),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(size: 13),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: round ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: round ? null : BorderRadius.circular(6),
                color: mark == _Mark.on
                    ? EncoreColors.amber
                    : mark == _Mark.some
                    ? EncoreColors.amber.withValues(alpha: 0.3)
                    : Colors.transparent,
                border: on ? null : Border.all(color: EncoreColors.white(0.25)),
              ),
              child: on
                  ? Center(
                      child: AppIcon(
                        mark == _Mark.on
                            ? TablerIcons.check
                            : TablerIcons.minus,
                        size: 12,
                        color: EncoreColors.ink,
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
