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
import '../reader_models.dart';
import '../score_view/score_page.dart';
import 'page_scrubber.dart';

/// A look through a score without opening it: one page at a time, large,
/// over a dark backdrop, with a [PageScrubber] under it. Scrub, tap the
/// page's left or right side, or use the arrow keys to move through it;
/// Esc, ✕ or the backdrop closes it.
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
  Widget build(BuildContext context) => Focus(
    autofocus: true,
    onKeyEvent: _key,
    child: Semantics(
      label: context.l10n.browsePreview,
      container: true,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: widget.onClose,
              child: const ColoredBox(color: Color(0xD9000000)),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: ScoreDocumentBuilder(
                score: widget.score,
                builder: (context, doc) => doc == null
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: EncoreColors.amber,
                        ),
                      )
                    : _content(doc),
              ),
            ),
          ),
        ],
      ),
    ),
  );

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
        const SizedBox(height: 8),
        if (_count > 1)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: PageScrubber(page: _page, count: _count, onPage: _go),
            ),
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
              style: EncoreText.serif(size: 22),
            ),
            if (_count > 0)
              Text(
                context.l10n.detailsPageOf(_page + 1, _count),
                style: EncoreText.sans(
                  size: 12.5,
                  color: EncoreColors.white(0.6),
                ),
              ),
          ],
        ),
      ),
      Tooltip(
        message: context.l10n.commonClose,
        child: RoundIconButton(
          icon: TablerIcons.x,
          size: 40,
          iconSize: 15,
          background: EncoreColors.white(0.1),
          onTap: widget.onClose,
        ),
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
          ),
        ),
      ),
    ),
  );
}
