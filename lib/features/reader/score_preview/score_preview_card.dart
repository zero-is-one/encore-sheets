import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/pdf/measured_pages.dart';
import '../../../core/pdf/page_shape.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_document.dart';
import '../marks/page_markings.dart';
import '../reader_models.dart';
import '../score_view/score_page.dart';
import 'page_scrubber.dart';

/// A look through a score without opening it: a card over the dimmed
/// reader, one page at a time, with a [PageScrubber] between a previous
/// and a next arrow under it. Scrub, tap an arrow or the page's left or
/// right side, or use the arrow keys to move through it; Esc, ✕ or the
/// backdrop closes it.
class ScorePreviewCard extends StatefulWidget {
  const ScorePreviewCard({
    required this.score,
    required this.onClose,
    this.paper = Paper.white,
    this.page = 0,
    super.key,
  });

  final Score score;
  final Paper paper;

  /// 0-based page to start on.
  final int page;
  final VoidCallback onClose;

  @override
  State<ScorePreviewCard> createState() => _ScorePreviewCardState();
}

class _ScorePreviewCardState extends State<ScorePreviewCard> {
  late int _page = widget.page;
  int _count = 0;

  void _go(int p) {
    if (_count == 0) return;
    final next = p.clamp(0, _count - 1);
    if (next != _page) setState(() => _page = next);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape) {
      if (e is KeyDownEvent) widget.onClose();
    } else if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.arrowDown ||
        k == LogicalKeyboardKey.pageDown ||
        k == LogicalKeyboardKey.space) {
      _go(_page + 1);
    } else if (k == LogicalKeyboardKey.arrowLeft ||
        k == LogicalKeyboardKey.arrowUp ||
        k == LogicalKeyboardKey.pageUp) {
      _go(_page - 1);
    } else if (k == LogicalKeyboardKey.home) {
      _go(0);
    } else if (k == LogicalKeyboardKey.end) {
      _go(_count - 1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // A card over the reader, like Score details, so the screen behind
    // stays in view: never the whole window.
    final width = math.min(size.width - 32, 760.0);
    final height = math.min(size.height - 64, 820.0);
    return Focus(
      autofocus: true,
      onKeyEvent: _key,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: widget.onClose,
              child: const ColoredBox(color: EncoreColors.shadow),
            ),
          ),
          Center(
            child: SizedBox(
              width: width,
              height: height,
              child: Semantics(
                label: context.l10n.browsePreview,
                container: true,
                child: FrostedPanel(
                  radius: 24,
                  opacity: 0.97,
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
                  child: ScoreDocumentBuilder(
                    score: widget.score,
                    builder: (context, doc) => doc == null
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: EncoreColors.amber,
                            ),
                          )
                        : _content(doc),
                    errorBuilder: (context, _, retry) => _failed(retry),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The PDF won't open: says so, where the page would be.
  Widget _failed(VoidCallback retry) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 14,
                children: [
                  const AppIcon(
                    TablerIcons.file_alert,
                    size: 40,
                    color: EncoreColors.attention,
                  ),
                  Text(
                    l10n.scorePdfWontOpenTitle(widget.score.title),
                    textAlign: TextAlign.center,
                    style: EncoreText.serif(size: TextSize.headline),
                  ),
                  SoftButton(
                    label: l10n.commonRetry,
                    icon: TablerIcons.refresh,
                    onTap: retry,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _content(PdfDocument doc) {
    _count = doc.pages.length;
    if (_page >= _count) _page = (_count - 1).clamp(0, _count);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        const SizedBox(height: 14),
        Expanded(
          child: _count == 0
              ? const SizedBox.shrink()
              : MeasuredPages(document: doc, builder: (_) => _sheet(doc)),
        ),
        const SizedBox(height: 6),
        if (_count > 1) _scrubRow(),
      ],
    );
  }

  /// The scrub bar between a previous and a next arrow, each one page.
  Widget _scrubRow() {
    final l10n = context.l10n;
    Widget arrow(IconData icon, String tip, int to, bool can) =>
        RoundIconButton(
          tooltip: tip,
          icon: icon,
          size: 40,
          iconSize: 16,
          background: can ? EncoreColors.fillActive : EncoreColors.fillFaint,
          foreground: can ? Colors.white : EncoreColors.iconFaint,
          onTap: can ? () => _go(to) : null,
        );
    return Row(
      spacing: 12,
      children: [
        arrow(
          TablerIcons.chevron_left,
          l10n.settingsActionPrevious,
          _page - 1,
          _page > 0,
        ),
        Expanded(
          child: PageScrubber(page: _page, count: _count, onPage: _go),
        ),
        arrow(
          TablerIcons.chevron_right,
          l10n.settingsActionNext,
          _page + 1,
          _page < _count - 1,
        ),
      ],
    );
  }

  Widget _header() => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.score.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.serif(size: TextSize.headline),
            ),
            if (_count > 0)
              Text(
                context.l10n.detailsPageOf(_page + 1, _count),
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textTertiary,
                ),
              ),
          ],
        ),
      ),
      RoundIconButton(
        tooltip: context.l10n.commonClose,
        icon: TablerIcons.x,
        size: 40,
        iconSize: 15,
        background: EncoreColors.fillActive,
        onTap: widget.onClose,
      ),
    ],
  );

  /// The page, as large as fits; its left and right thirds step back and
  /// on.
  Widget _sheet(PdfDocument doc) => Center(
    child: AspectRatio(
      aspectRatio: pageAspect(doc, _page),
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          onTapUp: (d) {
            final x = d.localPosition.dx / box.maxWidth;
            if (x < 1 / 3) _go(_page - 1);
            if (x > 2 / 3) _go(_page + 1);
          },
          // No key per page: the last page stays up until the next is drawn.
          child: ScorePage(
            document: doc,
            pageNumber: _page + 1,
            paper: widget.paper,
            shadow: true,
            overlay: PageMarkings(
              scoreId: widget.score.id,
              document: doc,
              page: _page,
              paper: widget.paper,
            ),
          ),
        ),
      ),
    ),
  );
}
