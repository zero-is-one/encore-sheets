import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show Rect;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_work.dart';
import '../../core/csv_file.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/score.dart';
import '../../core/models/setlist.dart';
import '../../core/system_share.dart';
import 'page_choice.dart';
import 'print_sheets.dart';
import 'score_columns.dart';
import 'score_package.dart';
import 'share_export.dart';
import 'share_formats.dart';

/// A file to share or save, made when it's asked for.
class ShareFile {
  const ShareFile(this.name, this.mime, this.make);

  /// With its extension, safe on every system.
  final String name;
  final String mime;
  final Future<Uint8List> Function() make;
}

/// What the Share card was asked to make: some [scores] in a [format].
class ShareJob {
  const ShareJob({
    required this.format,
    required this.scores,
    required this.name,
    this.setlist,
    this.pages,
    this.layers = const {},
    this.pasted = false,
    this.oneFile = true,
    this.columns = const [],
  });

  final ShareFormat format;
  final List<Score> scores;

  /// What a file with all [scores] is called, without its extension.
  final String name;

  /// The setlist [scores] are, in its order.
  final Setlist? setlist;

  /// Just these pages of the one score; null for all.
  final PageRange? pages;

  /// The layers of markings on a PDF, and whether the music cut out or
  /// pasted goes along.
  final Set<int> layers;
  final bool pasted;

  /// All scores in one PDF, not one for each.
  final bool oneFile;
  final List<ScoreColumn> columns;

  /// Each score once: a setlist may play one twice, but its file is the
  /// same.
  static List<Score> once(List<Score> scores) {
    final seen = <int>{};
    return [
      for (final s in scores)
        if (seen.add(s.id)) s,
    ];
  }

  List<ShareFile> files(AppLocalizations l10n) {
    final whole = safeFileName(name);
    List<ShareFile> each(
      String extension,
      String mime,
      Future<Uint8List> Function(Score s) make,
    ) {
      final all = once(scores);
      final names = shareFileNames([for (final s in all) s.title], extension);
      return [
        for (final (i, s) in all.indexed)
          ShareFile(names[i], mime, () => make(s)),
      ];
    }

    switch (format) {
      case ShareFormat.pdf:
        if (scores.length == 1 && setlist == null) {
          return [
            ShareFile(
              '${scoreFileName(l10n, scores.single, pages: pages)}.pdf',
              _pdf,
              pdf,
            ),
          ];
        }
        return oneFile
            ? [ShareFile('$whole.pdf', _pdf, pdf)]
            : each(
                'pdf',
                _pdf,
                (s) => scorePdf(s, layers: layers, pasted: pasted),
              );
      case ShareFormat.encoreFile:
        return switch (setlist) {
          final l? => [
            ShareFile(
              '$whole.encoresetlist',
              'application/zip',
              () => setlistPackage(l),
            ),
          ],
          null => each('encorescore', 'application/zip', scorePackage),
        };
      case ShareFormat.textList:
        return [
          ShareFile(
            '$whole.txt',
            'text/plain',
            () async => utf8.encode(text(l10n)),
          ),
        ];
      case ShareFormat.spreadsheet:
        return [
          ShareFile(
            '$whole.csv',
            'text/csv',
            () async => scoresCsv(
              l10n,
              scores,
              name: name,
              columns: columns,
              numbered: setlist != null,
            ).bytes(),
          ),
        ];
    }
  }

  static const _pdf = 'application/pdf';

  /// All of it as one PDF.
  Future<Uint8List> pdf() => scores.length == 1
      ? scorePdf(scores.single, pages: pages, layers: layers, pasted: pasted)
      : scoresPdf(scores, layers: layers, pasted: pasted);

  /// The text list, a setlist's under its name.
  String text(AppLocalizations l10n) {
    final lines = scoresAsText(l10n, scores);
    return setlist == null ? lines : '$name\n\n$lines';
  }

  /// Opens the system share sheet, from [origin] where it points at
  /// something (iPad). A text list goes as text, not a file.
  Future<void> share(AppLocalizations l10n, {Rect? origin}) =>
      AppWork.during(() async {
        if (format == ShareFormat.textList) {
          await systemShare(
            ShareParams(text: text(l10n), sharePositionOrigin: origin),
          );
          return;
        }
        final all = files(l10n);
        await systemShare(
          ShareParams(
            files: [
              for (final f in all)
                XFile.fromData(await f.make(), name: f.name, mimeType: f.mime),
            ],
            fileNameOverrides: [for (final f in all) f.name],
            sharePositionOrigin: origin,
          ),
        );
      });

  /// Asks where to put it and saves it there: one file under the name
  /// chosen, or several in the folder chosen, none over a file that's there.
  /// Returns the names saved; null when cancelled.
  Future<List<String>?> save(AppLocalizations l10n) => AppWork.during(() async {
    final all = files(l10n);
    if (all.length == 1) {
      final file = all.single;
      final at = await getSaveLocation(
        suggestedName: file.name,
        acceptedTypeGroups: [
          XTypeGroup(
            label: format.title(l10n),
            extensions: [_extension(file.name)],
          ),
        ],
      );
      if (at == null) return null;
      // Made first: one that can't be made leaves the old file alone.
      final bytes = await file.make();
      final out = savedAs(at.path, _extension(file.name));
      await out.writeAsBytes(bytes, flush: true);
      return [_nameOf(out)];
    }
    final folder = await getDirectoryPath();
    if (folder == null) return null;
    final saved = <String>[];
    for (final f in all) {
      final bytes = await f.make();
      final out = freeFile('$folder${Platform.pathSeparator}${f.name}');
      await out.writeAsBytes(bytes, flush: true);
      saved.add(_nameOf(out));
    }
    return saved;
  });

  /// Opens the system print dialog.
  Future<void> print(AppLocalizations l10n) {
    // Asked for again each time another paper is picked: made once.
    late final made = pdf();
    return Printing.layoutPdf(
      name: files(l10n).first.name.replaceFirst(RegExp(r'\.pdf$'), ''),
      onLayout: (paper) async => fitToPaper(await made, paper),
    );
  }
}

/// Saving asks for a place with the computer's own window; on a tablet the
/// share sheet does that.
bool get canSaveFiles => const {
  TargetPlatform.windows,
  TargetPlatform.macOS,
  TargetPlatform.linux,
}.contains(defaultTargetPlatform);

String _extension(String name) => name.substring(name.lastIndexOf('.') + 1);

String _nameOf(File f) => f.uri.pathSegments.last;

/// The file to save at [path], as chosen in the save window. Windows leaves
/// a name typed without its [extension] so: it's added, and as the window
/// didn't ask about that name, no file there is replaced.
@visibleForTesting
File savedAs(String path, String extension) =>
    path.toLowerCase().endsWith('.${extension.toLowerCase()}')
    ? File(path)
    : freeFile('$path.$extension');

/// [path], or with a number after its name when there's a file there.
@visibleForTesting
File freeFile(String path) {
  final dot = path.lastIndexOf('.');
  var out = File(path);
  for (var n = 2; out.existsSync(); n++) {
    out = File('${path.substring(0, dot)} ($n)${path.substring(dot)}');
  }
  return out;
}

/// A file name for each of [titles], no two the same: together, one would
/// replace the other.
List<String> shareFileNames(List<String> titles, String extension) {
  final used = <String>{};
  return [
    for (final t in titles) '${_unused(safeFileName(t), used)}.$extension',
  ];
}

String _unused(String base, Set<String> used) {
  var name = base;
  for (var n = 2; !used.add(name.toLowerCase()); n++) {
    name = '$base ($n)';
  }
  return name;
}

/// "Scores 2026-12-27": what several scores, or a library's list, are
/// called.
String scoresFileName(AppLocalizations l10n, [DateTime? now]) =>
    l10n.shareListFileName(isoDay(now ?? DateTime.now()));
