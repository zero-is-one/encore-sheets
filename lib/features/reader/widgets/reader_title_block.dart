import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/press_tap.dart';

import '../reader_models.dart';

/// Centered title of the reader's top bar. Outside a setlist the composer
/// and page count sit under it; in a setlist its name sits above it in
/// violet ("Spring recital · 2 of 5"), with a short violet line below. The
/// whole block is one tap target opening the title dropdown
/// ([ReaderPop.info]): the score, plus its setlist when reading one.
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
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: l == null
                  ? [_title(), _byline(context)]
                  : [
                      _eyebrow(context, l, l.placeOf(setlistSlot)),
                      _title(),
                      const SizedBox(height: 3),
                      const _SetlistLine(),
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
      Text(
        context.l10n.toolbarSetlistEyebrow(l.name, at.number, at.of),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(
          size: TextSize.footnote,
          weight: FontWeight.w500,
          height: 16 / 12,
          color: EncoreColors.setlist,
        ),
      );

  Widget _title() => Text(
    score.title,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: EncoreText.serif(
      size: TextSize.title,
      weight: FontWeight.w500,
      height: 22 / 18,
    ),
  );
}

/// The violet line under the title while a setlist is read.
class _SetlistLine extends StatelessWidget {
  const _SetlistLine();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      color: EncoreColors.setlist,
      borderRadius: BorderRadius.all(Radius.circular(2)),
    ),
    child: SizedBox(width: 44, height: 4),
  );
}
