import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/pdf/pdf_text.dart';
import 'song_sheet_rows.dart';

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
    final line = _withoutTabs(raw).trimRight();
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

/// [line] with its tabs as the spaces up to the next eighth column, as text
/// editors show them: chords stay over the words they were put over.
String _withoutTabs(String line) {
  if (!line.contains('\t')) return line;
  final out = StringBuffer();
  for (final (i, part) in line.split('\t').indexed) {
    if (i > 0) out.write(' ' * (8 - out.length % 8));
    out.write(part);
  }
  return out.toString();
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

/// What a sheet is printed with: its lines as they fit across the page, the
/// fonts, and pictures of the lines those can't print. Made before printing,
/// which can then run in the background.
class SheetText {
  const SheetText._(this.fonts, this._lines, this._pictures);

  final PdfTextFonts fonts;

  /// The sheet's lines, long ones in several rows, so none can be taller
  /// than a page.
  final List<SheetLine> _lines;

  /// By line number, or by text and size for the headings.
  final Map<Object, List<TextPicture>> _pictures;

  static const _margin = 48.0;
  static const _chorusIndent = 18.0;
  static final _width = PdfPageFormat.a4.width - 2 * _margin;

  /// How wide a character of a lyric line is, at its size of 11.
  static const _columnWidth = 6.61;

  /// The most characters in one picture of text (well under a page), and
  /// of lyrics with chords, which is made smaller to fit across instead.
  static const _pictureText = 500;
  static const _pictureColumns = 90;

  static Future<SheetText> of(
    SongSheet sheet, {
    String fallbackTitle = '',
  }) async {
    final text = await PdfText.load();
    final pictures = <Object, List<TextPicture>>{};
    Future<List<TextPicture>> draw(
      String s, {
      required double size,
      bool bold = false,
      bool italic = false,
      double sharpness = 3,
    }) async => [
      for (final piece in textPieces(s, _pictureText))
        await PdfText.draw(
          piece,
          size: size,
          bold: bold,
          italic: italic,
          sharpness: sharpness,
          maxWidth: _width,
        ),
    ];

    for (final (s, size, bold) in [
      (sheet.title.isEmpty ? fallbackTitle : sheet.title, 20.0, true),
      (sheet.subtitle, 12.0, false),
      (sheet.composer, 12.0, false),
    ]) {
      if (text.covers(s)) continue;
      pictures[(s, size)] = await draw(s, size: size, bold: bold);
    }
    bool drawn(LyricLine l) => !text.covers(l.lyrics) || !text.covers(l.chords);
    final lines = [
      for (final l in sheet.lines)
        if (l is LyricLine)
          ...lyricRows(l, switch (l) {
            _ when !drawn(l) =>
              (_width - (l.chorus ? _chorusIndent : 0)) ~/ _columnWidth,
            LyricLine(chords: '') => _pictureText,
            _ => _pictureColumns,
          })
        else
          l,
    ];
    // A very long text drawn line by line takes a lot of memory.
    final sharpness = lines.length > 300 ? 2.0 : 3.0;
    for (final (i, l) in lines.indexed) {
      switch (l) {
        case CommentLine(text: final s) when !text.covers(s):
          pictures[i] = await draw(
            s,
            size: 11,
            italic: true,
            sharpness: sharpness,
          );
        case LyricLine(:final lyrics, :final chords) when drawn(l):
          pictures[i] = [
            await PdfText.draw(
              sharpness: sharpness,
              lyrics.isEmpty ? ' ' : lyrics,
              size: 11,
              chords: chords,
              // One with chords is made smaller instead, to keep them over
              // their words.
              maxWidth: chords.isEmpty ? _width : double.infinity,
            ),
          ];
        default:
      }
    }
    return SheetText._(text.fonts, lines, pictures);
  }
}

/// [sheet] printed on A4 pages with its [text]: the title, subtitle and
/// composer, then the lines (chords bold over their lyrics).
/// [fallbackTitle] heads it when the sheet names no title.
Future<Uint8List> songSheetPdf(
  SongSheet sheet,
  SheetText text, {
  String fallbackTitle = '',
}) {
  final fonts = text.fonts;
  final title = sheet.title.isNotEmpty ? sheet.title : fallbackTitle;
  // Text can run on over pages; pictures are each well under one.
  List<pw.Widget> print(Object key, String s, pw.Font font, double size) =>
      switch (text._pictures[key]) {
        final pieces? => [for (final p in pieces) pictureOf(p)],
        null => [
          pw.Text(
            s,
            overflow: pw.TextOverflow.span,
            style: pw.TextStyle(
              font: font,
              fontFallback: [fonts.symbols],
              fontSize: size,
            ),
          ),
        ],
      };
  Iterable<pw.Widget> body(int i, SheetLine l) => switch (l) {
    CommentLine(text: final s) => [
      for (final w in print(i, s, fonts.sansItalic, 11))
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 4, bottom: 2),
          child: w,
        ),
    ],
    LyricLine(:final lyrics, :final chords, :final chorus) => [
      // Chords stay on the page their words are on.
      pw.Inseparable(
        child: pw.Padding(
          padding: pw.EdgeInsets.only(
            left: chorus ? SheetText._chorusIndent : 0,
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (chords.isNotEmpty && !text._pictures.containsKey(i))
                ...print(#chords, chords, fonts.monoBold, 11),
              ...print(i, lyrics.isEmpty ? ' ' : lyrics, fonts.mono, 11),
            ],
          ),
        ),
      ),
    ],
  };
  final doc = pw.Document()
    ..addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(SheetText._margin),
        // Only checked in debug builds, per line.
        maxPages: 2000,
        build: (_) => [
          if (title.isNotEmpty)
            ...print((title, 20.0), title, fonts.sansBold, 20),
          if (sheet.subtitle.isNotEmpty)
            ...print((sheet.subtitle, 12.0), sheet.subtitle, fonts.sans, 12),
          if (sheet.composer.isNotEmpty)
            ...print((sheet.composer, 12.0), sheet.composer, fonts.sans, 12),
          if (title.isNotEmpty || sheet.composer.isNotEmpty)
            pw.SizedBox(height: 14),
          for (final (i, l) in text._lines.indexed) ...body(i, l),
        ],
      ),
    );
  return doc.save();
}
