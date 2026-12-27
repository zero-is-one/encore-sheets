import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/press_tap.dart';

import '../reader_models.dart';

/// Centered title of the reader's top bar. Outside a setlist the composer
/// and page count sit under it; in a setlist a violet eyebrow sits above it
/// ("SPRING RECITAL · 2 OF 5"). The whole block is one tap target opening
/// the title dropdown ([ReaderPop.info]): the score, plus its setlist when
/// reading one. A chevron beside the title, a tooltip and a hover fill
/// show that it opens something.
class ReaderTitleBlock extends StatelessWidget {
  const ReaderTitleBlock({
    required this.score,
    required this.setlist,
    this.setlistSlot = -1,
    required this.openPop,
    required this.onPop,
    super.key,
  });

  final Score score;
  final Setlist? setlist;
  final int setlistSlot;
  final ReaderPop? openPop;
  final ValueChanged<ReaderPop> onPop;

  @override
  Widget build(BuildContext context) {
    final l = setlist;
    final l10n = context.l10n;
    final tip = l == null
        ? l10n.toolbarTitleMenu
        : l10n.toolbarTitleMenuSetlist;
    // One target with one highlight shape, so the eyebrow and the title
    // never draw separate, overlapping ink.
    // Opens on press, like the toolbar buttons beside it.
    return Tooltip(
      message: tip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        hint: tip,
        child: PressTap(
          onPress: () => onPop(ReaderPop.info),
          color: openPop == ReaderPop.info
              ? EncoreColors.fill
              : Colors.transparent,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 6,
              vertical: l == null ? 4 : 3,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: l == null
                  ? [_title(), _byline(context)]
                  : [
                      _eyebrow(context, l, l.placeOf(setlistSlot)),
                      const SizedBox(height: 1),
                      _title(),
                    ],
            ),
          ),
        ),
      ),
    );
  }

  /// Outside a setlist: composer and page count, or only the page count when
  /// there is no composer.
  Widget _byline(BuildContext context) => Text(
    score.composer.trim().isEmpty
        ? context.l10n.commonPageCount(score.pages)
        : context.l10n.toolbarComposerPages(score.composer, score.pages),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.caption,
      height: 16 / 11.5,
      color: EncoreColors.textMuted,
    ),
  );

  /// In a setlist: its name and position.
  Widget _eyebrow(BuildContext context, Setlist l, ({int number, int of}) at) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          const AppIcon(
            TablerIcons.playlist,
            size: 11,
            color: EncoreColors.setlist,
          ),
          Flexible(
            child: Text(
              context.l10n
                  .toolbarSetlistEyebrow(l.name, at.number, at.of)
                  .toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.label(color: EncoreColors.setlist),
            ),
          ),
        ],
      );

  /// The title, with a chevron for the dropdown it opens.
  Widget _title() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: Text(
          score.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: EncoreText.serif(
            size: TextSize.title,
            weight: FontWeight.w500,
            height: 22 / 18,
          ),
        ),
      ),
      const SizedBox(width: 6),
      AppIcon(
        TablerIcons.chevron_down,
        size: 13,
        color: setlist == null ? EncoreColors.textTertiary : EncoreColors.amber,
      ),
    ],
  );
}
