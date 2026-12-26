import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/library.dart';
import '../../../../core/models/score.dart';
import '../../../../core/pdf/document_builder.dart';
import '../../../../core/pdf/measured_pages.dart';
import '../../../../core/pdf/page_shape.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../../core/widgets/score_document.dart';
import '../../../backup/backup_actions.dart' show formatBytes;
import '../../marks/page_markings.dart';
import '../../reader_models.dart' show Paper;
import '../../score_view/score_page.dart';
import 'file_text.dart';
import 'replace_pdf.dart';

/// The step before a score's PDF is replaced: a page of the PDF it has
/// beside the same page of [to], both with the score's markings. The new
/// page can be changed until the two match, for a file with other pages in
/// front. Then Replace.
class ReplacePdfView extends StatefulWidget {
  const ReplacePdfView({
    required this.score,
    required this.to,
    required this.onReplace,
    required this.onCancel,
    this.onPickOther,
    this.page = 0,
    super.key,
  });

  /// The score that has the PDF ([pdfOwner]).
  final Score score;
  final NewPdf to;

  /// Replace, with where old page 0 is in the new PDF.
  final Future<void> Function(int shift) onReplace;
  final VoidCallback onCancel;

  /// Choose another file; null when there's nothing to choose (a newer copy
  /// from the cloud).
  final VoidCallback? onPickOther;

  /// The 0-based page of [score] to start on.
  final int page;

  @override
  State<ReplacePdfView> createState() => _ReplacePdfViewState();
}

class _ReplacePdfViewState extends State<ReplacePdfView> {
  late int _page = widget.page.clamp(0, widget.score.pages - 1);
  int _shift = 0;
  bool _busy = false;

  /// pdfrx shares open documents by name: one of its own per choice.
  static int _opened = 0;
  late PdfDocumentRef _ref = _open();

  PdfDocumentRef _open() => PdfDocumentRefData(
    widget.to.bytes,
    sourceName: 'replacement:${_opened++}',
  );

  @override
  void didUpdateWidget(ReplacePdfView old) {
    super.didUpdateWidget(old);
    if (identical(old.to, widget.to)) return;
    _ref = _open();
    _shift = 0;
  }

  Future<void> _replace() async {
    setState(() => _busy = true);
    await widget.onReplace(_shift);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pieces = Library.shared.itemsOf(widget.score).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(28, 18, 28, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                Text(
                  pieces > 0
                      ? l10n.fileReplaceBookTitle
                      : l10n.fileReplaceTitle,
                  style: EncoreText.sans(
                    size: TextSize.body,
                    weight: FontWeight.w600,
                  ),
                ),
                if (pieces > 0)
                  FileNotice(l10n.fileChangesBook(pieces, widget.score.title)),
                LayoutBuilder(
                  builder: (context, box) => box.maxWidth >= 520
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 22,
                          children: [
                            Expanded(flex: 5, child: _pages(l10n)),
                            Expanded(flex: 4, child: _facts(l10n)),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 16,
                          children: [_pages(l10n), _facts(l10n)],
                        ),
                ),
              ],
            ),
          ),
        ),
        _actions(l10n, pieces > 0),
      ],
    );
  }

  Widget _pages(AppLocalizations l10n) {
    final old = widget.score.pages;
    final pages = widget.to.pages;
    final at = _page + _shift;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        if (!Library.isMissing(widget.score))
          Expanded(
            child: _Side(
              label: l10n.fileReplaceNow(_page + 1),
              onBefore: _page > 0 ? () => setState(() => _page--) : null,
              onAfter: _page < old - 1 ? () => setState(() => _page++) : null,
              child: ScoreDocumentBuilder(
                score: widget.score,
                builder: (context, doc) => _sheet(doc, _page),
              ),
            ),
          ),
        Expanded(
          child: _Side(
            label: at >= 0 && at < pages
                ? l10n.fileReplaceNew(at + 1)
                : l10n.fileReplaceNoPage,
            onBefore: at > 0 ? () => _match(at - 1) : null,
            onAfter: at < pages - 1 ? () => _match(at + 1) : null,
            child: DocumentBuilder(
              documentRef: _ref,
              builder: (context, doc) => _sheet(doc, at),
            ),
          ),
        ),
      ],
    );
  }

  /// Puts new page [at] (kept inside the new PDF) beside the old page
  /// showing.
  void _match(int at) =>
      setState(() => _shift = at.clamp(0, widget.to.pages - 1) - _page);

  /// Page [page] of [doc] with the markings of the old page showing; an
  /// empty sheet while it loads, or when there's no such page.
  Widget _sheet(PdfDocument? doc, int page) {
    if (doc == null || page < 0 || page >= doc.pages.length) {
      return AspectRatio(
        aspectRatio: 0.72,
        child: ColoredBox(
          color: doc == null ? Colors.white : EncoreColors.fillRaised,
        ),
      );
    }
    return MeasuredPages(
      document: doc,
      builder: (_) => AspectRatio(
        aspectRatio: pageAspect(doc, page),
        child: ScorePage(
          document: doc,
          pageNumber: page + 1,
          paper: Paper.white,
          overlay: PageMarkings(
            scoreId: widget.score.id,
            document: doc,
            page: _page,
          ),
        ),
      ),
    );
  }

  Widget _facts(AppLocalizations l10n) {
    final to = widget.to;
    final small = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textTertiary,
    );
    final lost = markedPagesLost(
      widget.score,
      matchedPages(old: widget.score.pages, pages: to.pages, shift: _shift),
    );
    final place = sourcePlace(l10n, to.source);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(
          to.source.name.isEmpty ? l10n.filePdf : to.source.name,
          style: EncoreText.sans(size: TextSize.body),
        ),
        Text(
          [
            l10n.commonPageCount(to.pages),
            formatBytes(to.bytes.length, l10n.localeName),
            if (place.isNotEmpty) l10n.fileFrom(place),
          ].join(' · '),
          style: small,
        ),
        if (to.pages > 1 || widget.score.pages > 1)
          Text(l10n.fileReplaceMatch, style: small),
        if (lost > 0)
          FileNotice(
            // Without the old PDF there's no earlier version to keep them.
            Library.isMissing(widget.score)
                ? l10n.fileReplaceLostForGood(lost)
                : l10n.fileReplaceLost(lost),
          ),
        if (hasCrops(widget.score)) FileNotice(l10n.fileReplaceCrops),
        const SizedBox(height: 2),
        Text(l10n.fileReplaceStays, style: small),
        for (final (icon, text) in [
          (TablerIcons.brush, l10n.fileReplaceMarks),
          (TablerIcons.playlist, l10n.fileReplaceSetlists),
          (TablerIcons.metronome, l10n.fileReplacePractice),
        ])
          Row(
            spacing: 9,
            children: [
              AppIcon(icon, size: 16, color: EncoreColors.textSecondary),
              Expanded(
                child: Text(
                  text,
                  style: EncoreText.sans(size: TextSize.callout),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _actions(AppLocalizations l10n, bool book) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: EncoreColors.divider)),
    ),
    child: Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: [
        if (widget.onPickOther case final pick?)
          _soft(l10n.fileReplaceOther, _busy ? null : pick),
        _soft(l10n.commonCancel, _busy ? null : widget.onCancel),
        AmberButton(
          label: book ? l10n.fileReplaceDoBook : l10n.fileReplaceDo,
          height: 38,
          radius: 10,
          onTap: _busy ? null : () => unawaited(_replace()),
        ),
      ],
    ),
  );

  Widget _soft(String label, VoidCallback? onTap) =>
      SoftButton(label: label, height: 38, radius: 10, onTap: onTap);
}

/// One of the two pages compared, with its label and the buttons to the
/// pages before and after.
class _Side extends StatelessWidget {
  const _Side({
    required this.label,
    required this.child,
    this.onBefore,
    this.onAfter,
  });

  final String label;
  final Widget child;
  final VoidCallback? onBefore;
  final VoidCallback? onAfter;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      spacing: 6,
      children: [
        ClipRRect(borderRadius: BorderRadius.circular(3), child: child),
        Row(
          children: [
            _step(TablerIcons.chevron_left, l10n.fileReplaceBefore, onBefore),
            Expanded(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textSecondary,
                ),
              ),
            ),
            _step(TablerIcons.chevron_right, l10n.fileReplaceAfter, onAfter),
          ],
        ),
      ],
    );
  }

  Widget _step(IconData icon, String tooltip, VoidCallback? onTap) => Tap(
    onTap: onTap,
    radius: 9,
    tooltip: tooltip,
    child: SizedBox.square(
      dimension: 34,
      child: Center(
        child: AppIcon(
          icon,
          size: 16,
          color: onTap == null
              ? EncoreColors.disabledText
              : EncoreColors.textPrimary,
        ),
      ),
    ),
  );
}

/// Something to know before going on, on an amber tint.
class FileNotice extends StatelessWidget {
  const FileNotice(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: EncoreColors.attention.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(11),
    ),
    child: Text(text, style: EncoreText.sans(size: TextSize.footnote)),
  );
}
