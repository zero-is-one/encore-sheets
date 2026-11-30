import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../share/share_export.dart';
import 'logbook_math.dart';
import 'logbook_models.dart';

/// [report] over [logs] as a one-page PDF: totals, then a row per period.
Future<Uint8List> reportPdf(ReportTemplate report, List<DayLog> logs) {
  final rows = reportRows(report, logs);
  final minutes = rows.fold(0, (s, r) => s + r.minutes);
  final views = rows.fold(0, (s, r) => s + r.views);
  final doc = pw.Document(title: report.name);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (_) => [
        pw.Text(
          report.name,
          style: const pw.TextStyle(
            fontSize: 24,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          '${report.scope} · ${report.summary}',
          style: const pw.TextStyle(color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 18),
        pw.Row(
          children: [
            _total('Time played', formatMinutes(minutes)),
            _total('Views', '$views'),
            _total(
              'Average per ${report.period.unit}',
              formatMinutes(rows.isEmpty ? 0 : (minutes / rows.length).round()),
            ),
          ],
        ),
        pw.SizedBox(height: 18),
        pw.TableHelper.fromTextArray(
          headers: [report.period.label.replaceAll('ly', ''), 'Time', 'Views'],
          data: [
            for (final r in rows)
              [r.label, formatMinutes(r.minutes), '${r.views}'],
          ],
          headerStyle: const pw.TextStyle(fontWeight: pw.FontWeight.bold),
          cellAlignments: {
            1: pw.Alignment.centerRight,
            2: pw.Alignment.centerRight,
          },
        ),
        pw.SizedBox(height: 24),
        pw.Text(
          'Made with Encore Sheets on ${formatDay(DateTime.now())}',
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
        ),
      ],
    ),
  );
  return doc.save();
}

pw.Widget _total(String label, String value) => pw.Expanded(
  child: pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        label,
        style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
      ),
      pw.Text(
        value,
        style: const pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
      ),
    ],
  ),
);

/// Shares [report] as a PDF.
Future<void> shareReport(ReportTemplate report, List<DayLog> logs) async =>
    shareBytes(
      await reportPdf(report, logs),
      '${report.name}.pdf',
      'application/pdf',
    );

/// Shares what [boundary] paints as a PNG named [name].
Future<void> shareWidgetImage(GlobalKey boundary, String name) async {
  final box = boundary.currentContext?.findRenderObject();
  if (box is! RenderRepaintBoundary) return;
  final image = await box.toImage(pixelRatio: 3);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (data == null) return;
  await shareBytes(data.buffer.asUint8List(), '$name.png', 'image/png');
}
