import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../../core/library/library.dart';
import '../../../core/models/music_library.dart';
import '../../../core/models/score.dart';
import '../../../core/models/setlist.dart';
import '../../../core/values/value_match.dart';
import '../ai_models.dart';

/// A tool call the assistant got wrong (unknown id, missing argument…):
/// reported back as a tool error it can correct.
class ToolError implements Exception {
  ToolError(this.message);
  final String message;
}

/// The key under which a tool's result can carry a PNG (`Uint8List`):
/// sent as an image content block, and left out of the JSON.
const toolImage = r'$image';

/// The key under which a tool's result can carry a sound ([ToolAudio]):
/// sent as an audio content block, and left out of the JSON.
const toolAudio = r'$audio';

typedef ToolAudio = ({Uint8List bytes, String mime});

/// One MCP tool: what tools/list shows of it, and what runs it.
class McpTool {
  const McpTool({
    required this.name,
    required this.title,
    required this.description,
    required this.run,
    this.properties = const {},
    this.required = const [],
    this.readOnly = false,
    this.destructive = false,
  });

  final String name;
  final String title;
  final String description;
  final Map<String, Object?> properties;
  final List<String> required;

  /// Changes nothing (MCP's readOnlyHint).
  final bool readOnly;

  /// May change what's already there, not only add (destructiveHint).
  final bool destructive;

  final FutureOr<Map<String, Object?>> Function(
    Map<String, Object?> args,
    AiAssistant by,
  )
  run;

  Map<String, Object?> get definition => {
    'name': name,
    'title': title,
    'description': description,
    'inputSchema': {
      'type': 'object',
      'properties': properties,
      if (required.isNotEmpty) 'required': required,
    },
    'annotations': {
      'readOnlyHint': readOnly,
      if (!readOnly) 'destructiveHint': destructive,
      'openWorldHint': false,
    },
  };
}

/// JSON schema snippets the tools share.
abstract final class Schema {
  static const scoreId = {'type': 'integer', 'description': 'Score id'};
  static const text = {'type': 'string'};
  static const flag = {'type': 'boolean'};
  static Map<String, Object?> string(String description) => {
    'type': 'string',
    'description': description,
  };
  static Map<String, Object?> integer(
    String description, {
    int? min,
    int? max,
  }) => {
    'type': 'integer',
    'description': description,
    'minimum': ?min,
    'maximum': ?max,
  };
  static const fingerprint = {
    'type': 'string',
    'description':
        'The fingerprint that came with the indexes, so nothing else is '
        'changed if the user changed the list since',
  };
  static const strings = {
    'type': 'array',
    'items': {'type': 'string'},
  };
  static const skipBackup = {
    'type': 'boolean',
    'description':
        'Set only after the user said to go on without a backup. Lasts a '
        'day for this assistant.',
  };
}

/// Reading a tool's arguments, with errors the assistant can act on.
extension ToolArgs on Map<String, Object?> {
  String? text(String key) {
    final v = this[key];
    if (v == null) return null;
    if (v is! String) throw ToolError('$key must be a string');
    return v.trim();
  }

  String requiredText(String key) {
    final v = text(key);
    if (v == null || v.isEmpty) throw ToolError('$key is required');
    return v;
  }

  int? integer(String key, {int? min, int? max}) {
    final v = this[key];
    if (v == null) return null;
    final n = v is num ? v.toInt() : int.tryParse('$v');
    if (n == null) throw ToolError('$key must be a whole number');
    if ((min != null && n < min) || (max != null && n > max)) {
      throw ToolError('$key must be between ${min ?? '…'} and ${max ?? '…'}');
    }
    return n;
  }

  double? number(String key, {required double min, required double max}) {
    final v = this[key];
    if (v == null) return null;
    final n = v is num ? v.toDouble() : double.tryParse('$v');
    if (n == null || n.isNaN) throw ToolError('$key must be a number');
    if (n < min || n > max) {
      throw ToolError('$key must be between $min and $max');
    }
    return n;
  }

  bool flag(String key) => this[key] == true;

  /// Refuses a change by index when the list the indexes are from ([tool]'s)
  /// isn't as it was given out: [now] is its [fingerprintOf].
  void checkFingerprint(String now, String tool) {
    if (requiredText('fingerprint') == now) return;
    throw ToolError(
      'Nothing was changed: it changed since you listed it, so the indexes '
      'may name others now. Use $tool again.',
    );
  }

  /// Each object listed in [key] (at least one, [max] at most) put through
  /// [read], whose errors say which one is wrong.
  List<T> each<T>(
    String key,
    T Function(Map<String, Object?> item) read, {
    required int max,
  }) {
    final raw = this[key];
    if (raw is! List || raw.isEmpty) {
      throw ToolError('$key must list at least one');
    }
    if (raw.length > max) throw ToolError('At most $max $key');
    final out = <T>[];
    for (final (i, r) in raw.indexed) {
      if (r is! Map) throw ToolError('$key[$i] must be an object');
      try {
        out.add(read(r.cast<String, Object?>()));
      } on ToolError catch (e) {
        throw ToolError('$key[$i]: ${e.message}');
      }
    }
    return out;
  }

  List<String>? texts(String key) {
    final v = this[key];
    if (v == null) return null;
    if (v is! List) throw ToolError('$key must be a list of strings');
    return [
      for (final x in v)
        if ('$x'.trim() case final s when s.isNotEmpty) s,
    ];
  }

  /// Score ids in [key], each one in the library and not in the Trash.
  List<int>? scoreIds(String key) {
    final raw = this[key];
    if (raw == null) return null;
    if (raw is! List) throw ToolError('$key must be a list of score ids');
    final ids = <int>[];
    final unknown = <Object?>[];
    final trashed = <int>[];
    for (final r in raw) {
      final id = r is num ? r.toInt() : int.tryParse('$r');
      if (id != null && Library.shared.liveScore(id) != null) {
        ids.add(id);
      } else if (id != null && Library.shared.isTrashed(id)) {
        trashed.add(id);
      } else {
        unknown.add(r);
      }
    }
    if (unknown.isNotEmpty) {
      throw ToolError(
        'Unknown score ids: ${unknown.join(', ')}. Use list_scores.',
      );
    }
    if (trashed.isNotEmpty) {
      throw ToolError(
        'In the Trash: ${trashed.join(', ')}. Use restore_scores first.',
      );
    }
    return ids;
  }

  /// The score [key] names. One in the Trash can only be read: [trashed]
  /// lets it through.
  Score score(String key, {bool trashed = false}) {
    final id = integer(key);
    final s = id == null ? null : Library.shared.tryById(id);
    if (s == null) throw ToolError('No score with id ${this[key]}');
    if (!trashed && Library.shared.isTrashed(s.id)) {
      throw ToolError(
        '"${s.title}" is in the Trash. Use restore_scores first.',
      );
    }
    return s;
  }

  Setlist setlist(String key) {
    final id = this[key];
    final l = id is String ? Library.shared.setlistById(id) : null;
    if (l == null) throw ToolError('No setlist with id "$id"');
    return l;
  }
}

/// Tells whether [list], what a tool gives out by index, is still the same.
String fingerprintOf(Object? list) =>
    sha1.convert(utf8.encode(jsonEncode(list))).toString().substring(0, 16);

/// [l]'s name as the app shows it ("My library" for the unnamed first).
String libraryName(MusicLibrary l) => l.name.isEmpty ? 'My library' : l.name;

/// The library called [name].
MusicLibrary libraryNamed(String name) =>
    Library.shared.libraries
        .where((l) => sameValue(libraryName(l), name))
        .firstOrNull ??
    (throw ToolError('No library "$name". Use list_libraries.'));

/// [s]'s pages: its own, or for a piece inside a book, the book's pages it
/// shows.
int pagesOf(Score s) => s.isItem ? s.to - s.from + 1 : s.pages;

/// A date as the tools send it: the day, "2026-12-11".
String? day(DateTime? t) => t?.toIso8601String().substring(0, 10);

/// [s]'s categories by name: {"Instrument": ["Piano"]}.
Map<String, List<String>> categoriesByName(Score s) {
  final out = <String, List<String>>{};
  for (final l in Library.shared.libraries) {
    for (final c in l.categories) {
      final v = s.valuesIn(c.uid);
      if (v.isNotEmpty) (out[c.name] ??= []).addAll(v);
    }
  }
  return out;
}

/// What the tools say about a score.
Map<String, Object?> scoreJson(Score s) {
  final library = Library.shared;
  final cats = categoriesByName(s);
  final parent = library.parentOf(s);
  return {
    'id': s.id,
    'title': s.title,
    if (s.composer.isNotEmpty) 'composer': s.composer,
    if (s.era.isNotEmpty) 'genre': s.era,
    if (s.keySignature.isNotEmpty) 'key': s.keySignature,
    'pages': pagesOf(s),
    if (s.seconds != null) 'length_seconds': s.seconds,
    if (s.tags.isNotEmpty) 'tags': s.tags,
    if (cats.isNotEmpty) 'categories': cats,
    if (s.rating > 0) 'rating': s.rating,
    if (s.difficulty > 0) 'difficulty': s.difficulty,
    if (!library.hasOneLibrary && s.libraries.isNotEmpty)
      'libraries': [
        for (final uid in s.libraries)
          if (library.libraryByUid(uid) case final l?) libraryName(l),
      ],
    if (parent != null)
      'part_of': {
        'id': parent.id,
        'title': parent.title,
        'first_page': s.from + 1,
        'last_page': s.to + 1,
      },
    'last_opened': day(s.openedAt),
    if (s.addedAt != null) 'added': day(s.addedAt),
    if (s.annotated) 'annotated': true,
  };
}

/// What the tools say about a setlist (without its scores).
Map<String, Object?> setlistJson(Setlist l) => {
  'id': l.id,
  'name': l.name,
  if (l.meta.isNotEmpty) 'label': l.meta,
  if (l.folder.isNotEmpty) 'folder': l.folder,
  'score_count': l.scores.length,
  'length_minutes': ?l.minutes,
  if (l.playedAt != null) 'last_played': day(l.playedAt),
  if (l.addedAt != null) 'added': day(l.addedAt),
};
