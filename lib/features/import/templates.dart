import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/l10n/l10n.dart';

/// Blank manuscript pages a new score can start from.
enum ScoreTemplate {
  staff('Staff paper'),
  grand('Grand staff'),
  tab('Guitar tab'),
  lead('Lead sheet');

  const ScoreTemplate(this.defaultTitle);

  /// Title (and file name) of a score made from this template. Saved as
  /// user data the user can rename, so it stays in English.
  final String defaultTitle;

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

/// [pages] pages of [t] as a PDF (A4 portrait).
Future<Uint8List> templatePdf(ScoreTemplate t, {int pages = 2}) {
  final doc = pw.Document();
  for (var i = 0; i < pages; i++) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(42, 48, 42, 48),
        build: (_) => pw.CustomPaint(
          size: const PdfPoint(511, 746),
          painter: (canvas, size) => _paint(t, canvas, size, first: i == 0),
        ),
      ),
    );
  }
  return doc.save();
}

void _paint(
  ScoreTemplate t,
  PdfGraphics c,
  PdfPoint size, {
  required bool first,
}) {
  c
    ..setStrokeColor(PdfColors.grey800)
    ..setLineWidth(0.6);
  // PDF y runs up from the bottom.
  void lines(double top, int count, double gap) {
    for (var l = 0; l < count; l++) {
      final y = size.y - top - l * gap;
      c
        ..moveTo(0, y)
        ..lineTo(size.x, y);
    }
    c.strokePath();
  }

  void barline(double top, double bottom) {
    c
      ..moveTo(0, size.y - top)
      ..lineTo(0, size.y - bottom)
      ..moveTo(size.x, size.y - top)
      ..lineTo(size.x, size.y - bottom)
      ..strokePath();
  }

  switch (t) {
    case ScoreTemplate.staff:
      for (var s = 0; s < 12; s++) {
        lines(14 + s * 61.0, 5, 7);
      }
    case ScoreTemplate.grand:
      for (var s = 0; s < 6; s++) {
        final top = 20 + s * 122.0;
        lines(top, 5, 7);
        lines(top + 60, 5, 7);
        barline(top, top + 88);
      }
    case ScoreTemplate.tab:
      for (var s = 0; s < 9; s++) {
        final top = 18 + s * 82.0;
        lines(top, 6, 9);
        barline(top, top + 45);
      }
    case ScoreTemplate.lead:
      final start = first ? 110.0 : 20.0;
      if (first) {
        c
          ..setLineWidth(0.4)
          ..moveTo(size.x * 0.2, size.y - 40)
          ..lineTo(size.x * 0.8, size.y - 40)
          ..strokePath()
          ..setLineWidth(0.6);
      }
      for (var s = 0; s < (first ? 8 : 9); s++) {
        lines(start + s * 78.0, 5, 7);
      }
  }
}
