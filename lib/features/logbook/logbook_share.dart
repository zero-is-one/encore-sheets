import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/l10n/l10n.dart';
import '../../core/pdf/pdf_text.dart';
import '../share/share_export.dart';
import 'export/practice_csv.dart';
import 'logbook_math.dart';
import 'logbook_models.dart';

/// [report] over [logs] as a one-page PDF: totals, then a row per period.
Future<Uint8List> reportPdf(
  AppLocalizations l10n,
  ReportTemplate report,
  List<DayLog> logs,
) async {
  final rows = reportRows(l10n, report, logs);
  final minutes = reportMinutes(rows);
  final views = rows.fold(0, (s, r) => s + r.views);
  final number = NumberFormat.decimalPattern(l10n.localeName);
  const margin = 40.0;
  final width = PdfPageFormat.a4.width - 2 * margin;
  final text = await PdfText.load();
  Future<pw.Widget> total(String label, String value) async => pw.Expanded(
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        await text.widget(
          label,
          size: 10,
          color: PdfColors.grey700,
          maxWidth: width / 3 - 8,
        ),
        await text.widget(value, size: 18, bold: true, maxWidth: width / 3 - 8),
      ],
    ),
  );
  Future<pw.Widget> cell(String s, {bool bold = false}) =>
      text.widget(s, bold: bold, maxWidth: width / 3 - 16);

  final content = [
    await text.widget(report.name, size: 24, bold: true, maxWidth: width),
    pw.SizedBox(height: 4),
    await text.widget(
      report.subtitle(l10n),
      color: PdfColors.grey700,
      maxWidth: width,
    ),
    pw.SizedBox(height: 18),
    pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        await total(l10n.logbookTimePlayed, formatMinutes(l10n, minutes)),
        await total(l10n.logbookViews, number.format(views)),
        await total(
          report.period.averageLabel(l10n),
          formatMinutes(
            l10n,
            rows.isEmpty ? 0 : (minutes / rows.length).round(),
          ),
        ),
      ],
    ),
    pw.SizedBox(height: 18),
    pw.TableHelper.fromTextArray(
      headers: [
        await cell(report.period.label(l10n), bold: true),
        await cell(l10n.logbookTime, bold: true),
        await cell(l10n.logbookViews, bold: true),
      ],
      data: [
        for (final r in rows)
          [
            await cell(r.label),
            await cell(formatMinutes(l10n, r.minutes)),
            await cell(number.format(r.views)),
          ],
      ],
      cellAlignments: {
        1: pw.Alignment.centerRight,
        2: pw.Alignment.centerRight,
      },
    ),
    pw.SizedBox(height: 24),
    await text.widget(
      l10n.logbookMadeWith(formatDay(l10n, DateTime.now())),
      size: 9,
      color: PdfColors.grey600,
      maxWidth: width,
    ),
  ];
  final doc = pw.Document(title: report.name)
    ..addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(margin),
        build: (_) => content,
      ),
    );
  return doc.save();
}

/// Shares [report] as a PDF.
Future<void> shareReport(
  AppLocalizations l10n,
  ReportTemplate report,
  List<DayLog> logs,
) async => shareBytes(
  await reportPdf(l10n, report, logs),
  '${safeFileName(report.name)}.pdf',
  'application/pdf',
);

/// Shares [file] as a CSV; [origin] is the button, where iPad points.
Future<void> sharePracticeCsv(PracticeCsv file, {Rect? origin}) => shareBytes(
  file.bytes(),
  '${safeFileName(file.name)}.csv',
  'text/csv',
  origin: origin,
);

/// Shares what [boundary] paints as a PNG named [name].
Future<void> shareWidgetImage(GlobalKey boundary, String name) async {
  final box = boundary.currentContext?.findRenderObject();
  if (box is! RenderRepaintBoundary) return;
  final image = await box.toImage(pixelRatio: 3);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  if (data == null) return;
  await shareBytes(
    data.buffer.asUint8List(),
    '${safeFileName(name)}.png',
    'image/png',
  );
}
