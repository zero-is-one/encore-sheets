import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/l10n/l10n.dart';

/// The blank music papers that come with the app.
enum ScoreTemplate {
  staff,
  grand,
  tab,
  lead;

  String label(AppLocalizations l10n) => switch (this) {
    staff => l10n.importTemplateStaff,
    grand => l10n.importTemplateGrand,
    tab => l10n.importTemplateTab,
    lead => l10n.importTemplateLead,
  };

  String detail(AppLocalizations l10n) => switch (this) {
    staff => l10n.importTemplateStaffDetail,
    grand => l10n.importTemplateGrandDetail,
    tab => l10n.importTemplateTabDetail,
    lead => l10n.importTemplateLeadDetail,
  };
}

/// A printed line of a paper, in points from the top left of its
/// [paperArea].
typedef PaperLine = ({
  double x1,
  double y1,
  double x2,
  double y2,
  double width,
});

/// An A4 page in points, and the part of it inside the margins.
const paperPage = (width: 595.28, height: 841.89);
const paperArea = (left: 42.0, top: 48.0, width: 511.0, height: 746.0);

/// The lines of one page of [t]: the PDF and the picture shown of it are
/// both drawn from these. The [first] page of a lead sheet has room for
/// its title.
List<PaperLine> paperLines(ScoreTemplate t, {required bool first}) {
  final out = <PaperLine>[];
  final right = paperArea.width;
  void staff(double top, int count, double gap) {
    for (var l = 0; l < count; l++) {
      final y = top + l * gap;
      out.add((x1: 0, y1: y, x2: right, y2: y, width: 0.6));
    }
  }

  void barlines(double top, double bottom) {
    for (final x in [0.0, right]) {
      out.add((x1: x, y1: top, x2: x, y2: bottom, width: 0.6));
    }
  }

  switch (t) {
    case ScoreTemplate.staff:
      for (var s = 0; s < 12; s++) {
        staff(14 + s * 61.0, 5, 7);
      }
    case ScoreTemplate.grand:
      for (var s = 0; s < 6; s++) {
        final top = 20 + s * 122.0;
        staff(top, 5, 7);
        staff(top + 60, 5, 7);
        barlines(top, top + 88);
      }
    case ScoreTemplate.tab:
      for (var s = 0; s < 9; s++) {
        final top = 18 + s * 82.0;
        staff(top, 6, 9);
        barlines(top, top + 45);
      }
    case ScoreTemplate.lead:
      if (first) {
        out.add((x1: right * 0.2, y1: 40, x2: right * 0.8, y2: 40, width: 0.4));
      }
      for (var s = 0; s < (first ? 8 : 9); s++) {
        staff((first ? 110.0 : 20.0) + s * 78.0, 5, 7);
      }
  }
  return out;
}

/// [pages] pages of [t] as a PDF (A4 portrait).
Future<Uint8List> templatePdf(ScoreTemplate t, {int pages = 2}) {
  final doc = pw.Document();
  for (var i = 0; i < pages; i++) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.fromLTRB(
          paperArea.left,
          paperArea.top,
          paperArea.left,
          paperArea.top,
        ),
        build: (_) => pw.CustomPaint(
          size: PdfPoint(paperArea.width, paperArea.height),
          painter: (canvas, size) {
            canvas.setStrokeColor(PdfColors.grey800);
            for (final l in paperLines(t, first: i == 0)) {
              // PDF y runs up from the bottom.
              canvas
                ..setLineWidth(l.width)
                ..moveTo(l.x1, size.y - l.y1)
                ..lineTo(l.x2, size.y - l.y2)
                ..strokePath();
            }
          },
        ),
      ),
    );
  }
  return doc.save();
}
