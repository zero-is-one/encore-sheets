import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// One line of a song sheet as printed.
sealed class SheetLine {
  const SheetLine();
}

/// Lyrics with [chords] printed above them ('' : none), lined up by
/// character (both are drawn in a monospaced font). [chorus] indents it.
class LyricLine extends SheetLine {
  const LyricLine(this.lyrics, {this.chords = '', this.chorus = false});

  final String lyrics;
  final String chords;
  final bool chorus;
}

/// A comment or section label (`{comment: …}`), in italics.
class CommentLine extends SheetLine {
  const CommentLine(this.text);

  final String text;
}

/// A song sheet read from ChordPro or plain text.
class SongSheet {
  const SongSheet({
    this.title = '',
    this.subtitle = '',
    this.composer = '',
    this.lines = const [],
  });

  final String title;
  final String subtitle;
  final String composer;
  final List<SheetLine> lines;
}

/// Reads ChordPro [text]: `{title: …}`, `{subtitle: …}`, `{artist: …}` or
/// `{composer: …}`, comments, choruses, and `[C]` chords inside lyrics.
/// With [chords] off (plain text), brackets are left as they are and only
/// a `{title: …}` line is read as a directive.
SongSheet parseSongSheet(String text, {bool chords = true}) {
  var title = '', subtitle = '', composer = '';
  var chorus = false;
  final lines = <SheetLine>[];
  for (final raw
      in text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n')) {
    final line = raw.trimRight();
    final directive = RegExp(r'^\s*\{([^:}]+)(?::\s*(.*?))?\s*\}\s*$')
        .firstMatch(line);
    if (directive != null) {
      final name = directive.group(1)!.trim().toLowerCase();
      final value = directive.group(2)?.trim() ?? '';
      switch (name) {
        case 'title' || 't':
          title = value;
        case 'subtitle' || 'st' when chords:
          subtitle = value;
        case 'artist' || 'composer' || 'lyricist' when chords:
          if (composer.isEmpty) composer = value;
        case 'comment' ||
                'c' ||
                'comment_italic' ||
                'ci' ||
                'comment_box' ||
                'cb'
            when chords:
          lines.add(CommentLine(value));
        case 'start_of_chorus' || 'soc' when chords:
          chorus = true;
        case 'end_of_chorus' || 'eoc' when chords:
          chorus = false;
        default:
          if (!chords) lines.add(LyricLine(line));
      }
      continue;
    }
    if (chords && line.trimLeft().startsWith('#')) continue;
    lines.add(chords ? _withChords(line, chorus) : LyricLine(line));
  }
  // No blank lines at the start or end.
  while (lines.isNotEmpty && _blank(lines.first)) {
    lines.removeAt(0);
  }
  while (lines.isNotEmpty && _blank(lines.last)) {
    lines.removeLast();
  }
  return SongSheet(
    title: title,
    subtitle: subtitle,
    composer: composer,
    lines: lines,
  );
}

bool _blank(SheetLine l) =>
    l is LyricLine && l.lyrics.trim().isEmpty && l.chords.isEmpty;

/// Splits "[G]Amazing [C]grace" into a chord line over a lyric line.
LyricLine _withChords(String line, bool chorus) {
  final chords = StringBuffer();
  final lyrics = StringBuffer();
  var i = 0;
  for (final m in RegExp(r'\[([^\]]*)\]').allMatches(line)) {
    lyrics.write(line.substring(i, m.start));
    i = m.end;
    // A chord never overlaps the one before: push the lyrics along.
    while (lyrics.length < chords.length) {
      lyrics.write(' ');
    }
    while (chords.length < lyrics.length) {
      chords.write(' ');
    }
    chords
      ..write(m.group(1))
      ..write(' ');
  }
  lyrics.write(line.substring(i));
  return LyricLine(
    lyrics.toString(),
    chords: chords.toString().trimRight(),
    chorus: chorus,
  );
}

/// [sheet] printed on A4 pages: the title, subtitle and composer, then the
/// lines (chords bold over their lyrics). [fallbackTitle] heads it when
/// the sheet names no title.
Future<Uint8List> songSheetPdf(SongSheet sheet, {String fallbackTitle = ''}) {
  final mono = pw.Font.courier();
  final monoBold = pw.Font.courierBold();
  final title = sheet.title.isNotEmpty ? sheet.title : fallbackTitle;
  pw.Widget body(SheetLine l) => switch (l) {
    CommentLine(:final text) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 4, bottom: 2),
      child: pw.Text(
        _latin(text),
        style: pw.TextStyle(font: pw.Font.helveticaOblique(), fontSize: 11),
      ),
    ),
    LyricLine(:final lyrics, :final chords, :final chorus) => pw.Padding(
      padding: pw.EdgeInsets.only(left: chorus ? 18 : 0),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (chords.isNotEmpty)
            pw.Text(
              _latin(chords),
              style: pw.TextStyle(font: monoBold, fontSize: 11),
            ),
          pw.Text(
            lyrics.isEmpty ? ' ' : _latin(lyrics),
            style: pw.TextStyle(font: mono, fontSize: 11),
          ),
        ],
      ),
    ),
  };
  final doc = pw.Document()
    ..addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(48, 48, 48, 48),
        build: (_) => [
          if (title.isNotEmpty)
            pw.Text(
              _latin(title),
              style: pw.TextStyle(font: pw.Font.helveticaBold(), fontSize: 20),
            ),
          if (sheet.subtitle.isNotEmpty)
            pw.Text(
              _latin(sheet.subtitle),
              style: const pw.TextStyle(fontSize: 12),
            ),
          if (sheet.composer.isNotEmpty)
            pw.Text(
              _latin(sheet.composer),
              style: const pw.TextStyle(fontSize: 12),
            ),
          if (title.isNotEmpty || sheet.composer.isNotEmpty)
            pw.SizedBox(height: 14),
          for (final l in sheet.lines) body(l),
        ],
      ),
    );
  return doc.save();
}

/// The built-in PDF fonts only cover Latin-1: anything past it prints as
/// "?" rather than failing.
String _latin(String s) =>
    String.fromCharCodes([for (final c in s.runes) c <= 0xFF ? c : 0x3F]);
