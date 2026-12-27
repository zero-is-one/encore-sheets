import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/annotation/layers/score_layers.dart';
import '../../reader/marks/score_marks.dart';
import '../../reader/marks/score_marks_json.dart';
import '../../share/score_package.dart';
import '../../sync/local/fingerprints.dart';
import 'pdf_key.dart';

/// A file players may fetch: asked for by its fingerprint ([hash]), which
/// they check it against.
class OutgoingFile {
  OutgoingFile.disk(this.file, {required this.hash, required this.size})
    : bytes = null;
  OutgoingFile.memory(Uint8List this.bytes)
    : file = null,
      hash = hashBytes(bytes),
      size = bytes.length;

  final File? file;
  final Uint8List? bytes;
  final String hash;
  final int size;

  static const _chunk = 64 * 1024;

  /// Its bytes from [from] on, in chunks read as they're sent.
  Stream<List<int>> read(int from) async* {
    if (bytes case final b?) {
      for (var at = from; at < b.length; at += _chunk) {
        final end = at + _chunk;
        yield Uint8List.sublistView(b, at, end < b.length ? end : b.length);
      }
      return;
    }
    final f = await file!.open();
    try {
      await f.setPosition(from);
      while (true) {
        final b = await f.read(_chunk);
        if (b.isEmpty) return;
        yield b;
      }
    } finally {
      await f.close();
    }
  }
}

/// One of the leader's scores, made ready to send: its PDF, and a small
/// file with its details, ink and marks. The markings are as they were
/// when it was made.
class OutgoingScore {
  const OutgoingScore({
    required this.uid,
    required this.key,
    required this.pdf,
    required this.extra,
  });

  final String uid;

  /// Its [PdfKey].
  final String key;
  final OutgoingFile pdf;
  final OutgoingFile extra;

  /// Reads [s]'s PDF and markings (without [markings], neither
  /// its ink nor what's the leader's own: practice notes, bookmarks, tags
  /// and rating). Null if it can't be read.
  static Future<OutgoingScore?> of(Score s, {required bool markings}) async {
    final key = await PdfKey.of(s);
    if (key == null) return null;
    final path = Library.pathOf(s);
    final pdf = path != null && !s.isItem
        ? OutgoingFile.disk(
            File(path),
            hash: key,
            size: File(path).lengthSync(),
          )
        // An item is sent as only its own pages, not the whole book.
        : OutgoingFile.memory(await scorePdfBytes(s));
    final marks = marksToJson(ScoreMarks.of(s.id));
    // What it keeps for pages of its book it no longer shows.
    if (s.isItem) clipMarks(marks, s.pages);
    if (!markings) {
      marks
        ..remove('notes')
        ..remove('bookmarks');
    }
    final extra = {
      'score': {
        'title': s.title,
        'composer': s.composer,
        'era': s.era,
        'pages': s.pages,
        if (markings) ...{'tags': s.tags, 'rating': s.rating},
        'difficulty': s.difficulty,
        'key': s.keySignature,
        'seconds': s.seconds,
      },
      if (markings)
        'ink': ScoreInk.of(s.id).toShare(pages: s.isItem ? s.pages : null),
      'marks': marks,
    };
    return OutgoingScore(
      uid: s.uid,
      key: key,
      pdf: pdf,
      extra: OutgoingFile.memory(utf8.encode(jsonEncode(extra))),
    );
  }

  Map<String, Object?> toJson() => {
    'uid': uid,
    'key': key,
    'pdf': pdf.hash,
    'pdfSize': pdf.size,
    'extra': extra.hash,
    'extraSize': extra.size,
  };
}

/// [OutgoingScore.toJson], as a player hears it.
class IncomingScore {
  const IncomingScore({
    required this.uid,
    required this.key,
    required this.pdf,
    required this.pdfSize,
    required this.extra,
    required this.extraSize,
  });

  /// Null unless the fingerprints are fingerprints: they name files.
  static IncomingScore? fromJson(Map<Object?, Object?> j) {
    final uid = j['uid'];
    final key = j['key'];
    final pdf = j['pdf'];
    final extra = j['extra'];
    if (uid is! String || key is! String) return null;
    if (pdf is! String || extra is! String) return null;
    final hash = RegExp(r'^[0-9a-f]{40}$');
    if (!hash.hasMatch(pdf) || !hash.hasMatch(extra)) return null;
    return IncomingScore(
      uid: uid,
      key: key,
      pdf: pdf,
      pdfSize: (j['pdfSize'] as num?)?.toInt() ?? 0,
      extra: extra,
      extraSize: (j['extraSize'] as num?)?.toInt() ?? 0,
    );
  }

  final String uid;
  final String key;
  final String pdf;
  final int pdfSize;
  final String extra;
  final int extraSize;
}
