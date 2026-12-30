import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/press_tap.dart';

import '../reader_models.dart';
import 'top_bar_button.dart';

/// Centered title of the reader's top bar, with a gray caret after it
/// (pointing up while its dropdown is open). Outside a setlist the composer
/// and page count sit under it; in a setlist its name sits above it in
/// violet ("Spring recital · 2 of 5"), and a violet line as wide as that
/// name runs along the bar's bottom edge, drawn like an open button's amber
/// line ([TopBarButton]). On a line of its own above the buttons ([ownLine])
/// there's no violet line, as the bar's edge is below them. The whole block is one tap target opening the
/// title dropdown ([ReaderPop.info]): the score, plus its setlist when
/// reading one.
class ReaderTitleBlock extends StatelessWidget {
  const ReaderTitleBlock({
    required this.score,
    required this.setlist,
    this.setlistSlot = -1,
    required this.openPop,
    required this.onPop,
    this.ownLine = false,
    super.key,
  });

  final Score score;
  final Setlist? setlist;
  final int setlistSlot;
  final ReaderPop? openPop;
  final ValueChanged<ReaderPop> onPop;

  /// It has the bar's width to itself, on a line above the buttons
  /// [lineHeightIn] high.
  final bool ownLine;

  /// The violet line along the bar's bottom edge in a setlist.
  static const lineKey = ValueKey('title-setlist-line');

  /// The caret after the title.
  static const caretKey = ValueKey('title-caret');

  /// Space on each side of the text, inside the pressed surface.
  static const _sidePadding = 8.0;

  /// Room above and below the pressed surface on a line of its own.
  static const _lineInset = 2.0;

  /// How high the title's own line is: more with larger text, which phones
  /// are often set to.
  static double lineHeightIn(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final text =
        scaler.scale(TextSize.footnote) * _eyebrowStyle.height! +
        scaler.scale(TextSize.title) * _titleStyle.height!;
    return math.max(44, (text + 2 * _lineInset + 2).ceilToDouble());
  }

  @override
  Widget build(BuildContext context) {
    final l = setlist;
    final l10n = context.l10n;
    final tip = l == null
        ? l10n.toolbarTitleMenu
        : l10n.toolbarTitleMenuSetlist;
    final open = openPop == ReaderPop.info;
    final at = l?.placeOf(setlistSlot);
    final eyebrow = l == null
        ? null
        : l10n.toolbarSetlistEyebrow(l.name, at!.number, at.of);
    // One target with one highlight shape, so the eyebrow and the title
    // never draw separate, overlapping ink.
    // Opens on press, like the toolbar buttons beside it.
    return Tooltip(
      message: tip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        hint: tip,
        child: SizedBox(
          height: ownLine ? lineHeightIn(context) : TopBarButton.height,
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  // Room above and below the pressed surface, as the
                  // buttons beside it leave for their focus ring.
                  padding: EdgeInsets.symmetric(
                    vertical: ownLine ? _lineInset : 4,
                  ),
                  child: PressTap(
                    onPress: () => onPop(ReaderPop.info),
                    minHit: ownLine
                        ? lineHeightIn(context)
                        : TopBarButton.height,
                    color: open ? EncoreColors.fill : Colors.transparent,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _sidePadding,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: eyebrow == null
                            ? [_titleRow(open), _byline(context)]
                            : [_eyebrow(eyebrow), _titleRow(open)],
                      ),
                    ),
                  ),
                ),
                if (eyebrow != null && !ownLine)
                  Positioned(
                    bottom: 0,
                    height: 3,
                    width: _eyebrowWidth(
                      context,
                      eyebrow,
                      box.maxWidth - 2 * _sidePadding,
                    ),
                    child: const IgnorePointer(
                      child: DecoratedBox(
                        key: lineKey,
                        decoration: BoxDecoration(
                          color: EncoreColors.setlist,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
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

  /// How wide [text] draws as the eyebrow, at most [max] (where it's cut
  /// off with an ellipsis).
  double _eyebrowWidth(BuildContext context, String text, double max) {
    final painter = TextPainter(
      // Merged with the inherited style, as [Text] draws it.
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(_eyebrowStyle),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.clamp(0.0, max < 0 ? 0.0 : max);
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
  Widget _eyebrow(String text) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: _eyebrowStyle,
  );

  static final _eyebrowStyle = EncoreText.sans(
    size: TextSize.footnote,
    weight: FontWeight.w500,
    height: 16 / 12,
    color: EncoreColors.setlist,
  );

  /// The title, and the caret after it.
  Widget _titleRow(bool open) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(child: _title()),
      const SizedBox(width: 2),
      AppIcon(
        open ? TablerIcons.chevron_up : TablerIcons.chevron_down,
        key: caretKey,
        color: EncoreColors.textMuted,
      ),
    ],
  );

  Widget _title() => Text(
    score.title,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: _titleStyle,
  );

  static final _titleStyle = EncoreText.serif(
    size: TextSize.title,
    weight: FontWeight.w500,
    height: 22 / 18,
  );
}
