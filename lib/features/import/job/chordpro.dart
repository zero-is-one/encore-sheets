import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/pdf/pdf_text.dart';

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

/// What a sheet is printed with: the fonts, and pictures of the lines they
/// can't print. Made before printing, which can then run in the background.
class SheetText {
  const SheetText._(this.fonts, this._pictures);

  final PdfTextFonts fonts;

  /// By line number, or by text and size for the headings.
  final Map<Object, TextPicture> _pictures;

  static const _margin = 48.0;

  static Future<SheetText> of(
    SongSheet sheet, {
    String fallbackTitle = '',
  }) async {
    final text = await PdfText.load();
    final width = PdfPageFormat.a4.width - 2 * _margin;
    final pictures = <Object, TextPicture>{};
    Future<void> heading(String s, double size, {bool bold = false}) async {
      if (text.covers(s)) return;
      pictures[(s, size)] = await PdfText.draw(
        s,
        size: size,
        bold: bold,
        maxWidth: width,
      );
    }

    await heading(
      sheet.title.isEmpty ? fallbackTitle : sheet.title,
      20,
      bold: true,
    );
    await heading(sheet.subtitle, 12);
    await heading(sheet.composer, 12);
    // A very long text drawn line by line takes a lot of memory.
    final sharpness = sheet.lines.length > 300 ? 2.0 : 3.0;
    for (final (i, l) in sheet.lines.indexed) {
      switch (l) {
        case CommentLine(text: final s) when !text.covers(s):
          pictures[i] = await PdfText.draw(
            s,
            sharpness: sharpness,
            size: 11,
            italic: true,
            maxWidth: width,
          );
        case LyricLine(:final lyrics, :final chords)
            when !text.covers(lyrics) || !text.covers(chords):
          pictures[i] = await PdfText.draw(
            sharpness: sharpness,
            lyrics.isEmpty ? ' ' : lyrics,
            size: 11,
            chords: chords,
            // One with chords is made smaller instead, to keep them over
            // their words.
            maxWidth: chords.isEmpty ? width : double.infinity,
          );
        default:
      }
    }
    return SheetText._(text.fonts, pictures);
  }
}

/// [sheet] printed on A4 pages with [text]: the title, subtitle and
/// composer, then the lines (chords bold over their lyrics).
/// [fallbackTitle] heads it when the sheet names no title.
Future<Uint8List> songSheetPdf(
  SongSheet sheet,
  SheetText text, {
  String fallbackTitle = '',
}) {
  final fonts = text.fonts;
  final title = sheet.title.isNotEmpty ? sheet.title : fallbackTitle;
  pw.Widget print(Object key, String s, pw.Font font, double size) =>
      switch (text._pictures[key]) {
        final p? => pictureOf(p),
        null => pw.Text(
          s,
          style: pw.TextStyle(
            font: font,
            fontFallback: [fonts.symbols],
            fontSize: size,
          ),
        ),
      };
  pw.Widget body(int i, SheetLine l) => switch (l) {
    CommentLine(text: final s) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 4, bottom: 2),
      child: print(i, s, fonts.sansItalic, 11),
    ),
    LyricLine(:final lyrics, :final chords, :final chorus) => pw.Padding(
      padding: pw.EdgeInsets.only(left: chorus ? 18 : 0),
      child: text._pictures.containsKey(i)
          ? print(i, lyrics, fonts.mono, 11)
          : pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (chords.isNotEmpty)
                  print(#chords, chords, fonts.monoBold, 11),
                print(#lyrics, lyrics.isEmpty ? ' ' : lyrics, fonts.mono, 11),
              ],
            ),
    ),
  };
  final doc = pw.Document()
    ..addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(SheetText._margin),
        build: (_) => [
          if (title.isNotEmpty) print((title, 20.0), title, fonts.sansBold, 20),
          if (sheet.subtitle.isNotEmpty)
            print((sheet.subtitle, 12.0), sheet.subtitle, fonts.sans, 12),
          if (sheet.composer.isNotEmpty)
            print((sheet.composer, 12.0), sheet.composer, fonts.sans, 12),
          if (title.isNotEmpty || sheet.composer.isNotEmpty)
            pw.SizedBox(height: 14),
          for (final (i, l) in sheet.lines.indexed) body(i, l),
        ],
      ),
    );
  return doc.save();
}
