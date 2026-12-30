import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/earlier_versions.dart';
import '../../core/library/library.dart';
import '../../core/library/pdf_pages.dart';
import '../../core/models/score.dart';
import '../../core/own_route.dart';
import '../../core/pdf/measured_pages.dart';
import '../../core/pdf/page_shape.dart';
import '../../core/theme/encore_colors.dart';
import '../../core/unsaved_work.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/arriving_pdf_notice.dart';
import '../../core/widgets/missing_pdf_notice.dart';
import '../../core/widgets/score_document.dart';
import '../import/job/import_report.dart';
import '../import/paper/widgets/paper_dialog.dart';
import '../reader/settings/pages/ask_passcode.dart';
import '../reader/settings/restrictions.dart';
import '../reader/widgets/pdf_open_failed_notice.dart';
import '../report/problem_messages.dart';
import '../trash/earlier_version_actions.dart';
import '../trash/in_trash_toast.dart';
import 'page_draft.dart';
import 'page_editor_actions.dart';
import 'page_editor_model.dart';
import 'widgets/escape_leaves.dart';
import 'widgets/floating_toast.dart';
import 'widgets/insert_pages_menu.dart';
import 'widgets/marked_page.dart';
import 'widgets/page_action_bar.dart';
import 'widgets/page_editor_header.dart';
import 'widgets/page_grid.dart';
import 'widgets/page_thumb.dart';
import 'page_editor_body.dart';

export 'page_editor_body.dart';

/// Full-screen grid of a score's pages: drag to reorder; select to rotate,
/// duplicate, delete, extract or drag several at once; insert pages from
/// another score or a file, or blank ones. Undo steps back through it all.
/// Done writes the pages back to the score's PDF, and its ink and
/// marks follow their pages.
class PageEditorScreen extends StatelessWidget {
  const PageEditorScreen({
    required this.score,
    this.pageCount,
    this.thumbBuilder,
    super.key,
  });

  final Score score;

  /// Pages to start with when [thumbBuilder] is given (default: the
  /// score's page count). Otherwise the test PDF's page count is used.
  final int? pageCount;

  /// Draws a page; tests pass one to skip loading and rendering the PDF.
  final PageThumbBuilder? thumbBuilder;

  static Future<void> open(BuildContext context, {required Score score}) async {
    if (pagesInHand.contains(score.id)) {
      return showAppToast(context, context.l10n.pagesStillChanging);
    }
    hideToastAbout(pagesToast(score.id));
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PageEditorScreen(score: score)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final thumb = thumbBuilder;
    return Scaffold(
      backgroundColor: EncoreColors.night,
      body: thumb != null
          ? PageEditorBody(
              score: score,
              pageCount: pageCount ?? score.pages,
              thumb: thumb,
              writes: false,
            )
          : ScoreDocumentBuilder(
              score: score,
              errorBuilder: (context, _, retry) => EscapeLeaves(
                child: PdfOpenFailedNotice(score: score, onRetry: retry),
              ),
              missingBuilder: (context, {required arriving}) => EscapeLeaves(
                child: arriving
                    ? ArrivingPdfNotice(score: score)
                    : MissingPdfNotice(score: score),
              ),
              builder: (context, document) => document == null
                  ? const EscapeLeaves(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: EncoreColors.amber,
                        ),
                      ),
                    )
                  : MeasuredPages(
                      document: document,
                      builder: (context) => PageEditorBody(
                        score: score,
                        pageCount: document.pages.length,
                        aspectOf: (page) => pageAspect(document, page - 1),
                        thumb: (context, page) => MarkedPage(
                          score: score,
                          document: document,
                          pageNumber: page,
                        ),
                      ),
                    ),
            ),
    );
  }
}

