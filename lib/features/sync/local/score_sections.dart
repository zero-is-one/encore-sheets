import '../../../core/library/library.dart';
import '../../../core/library/page_ids.dart';
import '../../../core/models/score.dart';
import '../../../core/models/score_section.dart';
import '../../../core/storage/app_storage.dart';
import '../../reader/annotation/layers/annotation_layer.dart';
import '../model/snapshot.dart';
import 'stamp_sync.dart';

/// Where a library's documents are read from: this device's storage, or a
/// backup's.
abstract class DocSource {
  /// Document [name] ("marks/3", "midi"); null if there is none.
  Map<String, Object?>? read(String name);
}

/// This device's documents.
class StorageDocs implements DocSource {
  const StorageDocs();

  @override
  Map<String, Object?>? read(String name) => AppStorage.read(name);
}

/// The fingerprint of a library file by its relative path; null when it's
/// missing.
typedef FileLookup = Future<FileRef?> Function(String relative);

/// The practice settings that belong to a score's details (the rest of
/// `practice/<id>` is the linked track, or this device's own recordings).
const practiceDetailKeys = ['metronome', 'tuner'];

/// A score's own [layers] as sync compares them: hiding one isn't an edit
/// of the score.
List<Object?> layersForSync(List<Object?> layers) => [
  for (final l in layers)
    if (l is Map) {...l}..remove('visible') else l,
];

/// Reads the parts of scores ([ScoreSection]) from one library's
/// documents, as sync compares them.
class SectionReader {
  SectionReader(this.docs, this.files, this.stamps, {this.pending = const {}});

  final DocSource docs;
  final FileLookup files;
  final StampMapper stamps;

  /// Library files still on their way from a backup (`PendingFiles`).
  final Set<String> pending;

  /// The parts read so far whose file is one of [pending]
  /// ([Snapshot.coming]).
  final Set<String> coming = {};

  late final Map<String, Object?> _midi =
      ((docs.read('midi')?['scores'] as Map?) ?? const {}).cast();

  Future<Map<ScoreSection, SectionValue>> read(Score s) async {
    final id = s.id;
    SectionValue v(ScoreSection section, Object? data) =>
        SectionValue(at: s.editedAt(section).toUtc(), data: data);
    final practice = docs.read('practice/$id') ?? const {};
    // Only while nothing was edited since.
    const back = ScoreSection.display;
    final recovered =
        s.edited[back] != null &&
        ScoreSection.values.every(
          (x) => x == back || s.editedAt(back).isAfter(s.editedAt(x)),
        );
    return {
      if (recovered) back: v(back, null),
      ScoreSection.document: v(ScoreSection.document, await _document(s)),
      ScoreSection.details: v(ScoreSection.details, {
        ...scoreDetailsJson(s),
        'marks': docs.read('marks/$id') ?? const <String, Object?>{},
        'practice': {
          for (final k in practiceDetailKeys)
            if (practice[k] != null) k: practice[k],
        },
      }),
      ScoreSection.groups: v(ScoreSection.groups, {
        'libraries': [...s.libraries]..sort(),
      }),
      ScoreSection.midi: v(ScoreSection.midi, _midi['$id']),
      ScoreSection.annotations: v(
        ScoreSection.annotations,
        _ink(docs.read('ink/$id')),
      ),
      ScoreSection.audio: v(
        ScoreSection.audio,
        await _track(s, (practice['track'] as Map?)?.cast()),
      ),
    };
  }

  Future<Map<String, Object?>> _document(Score s) async {
    final f = s.file;
    final own = !s.isItem && f != null && !f.startsWith('asset:');
    final pdf = own ? await _file(s, ScoreSection.document, f) : null;
    return {
      'pages': s.pages,
      if (s.isItem) 'item': {'parent': s.parent, 'from': s.from, 'to': s.to},
      if (!s.isItem && f != null && f.startsWith('asset:')) 'asset': f,
      'pdf': ?pdf?.toJson(),
      if (!s.isItem) 'ids': ?PageIds.read(docs.read('pages/${s.id}'), s.pages),
    };
  }

  /// The file at [path] that [section] of [s] uses; null when it's missing.
  Future<FileRef?> _file(Score s, ScoreSection section, String path) async {
    final ref = await files(path);
    if (ref == null && pending.contains(path)) {
      coming.add(Snapshot.comingPart(s.uid, section));
    }
    return ref;
  }

  /// Ink with its custom stamps named by sync id, and the score's own
  /// layers (which are hidden is up to each device); null when there's
  /// neither.
  Object? _ink(Map<String, Object?>? ink) {
    if (ink == null) return null;
    final pages = {
      for (final e in ink.entries)
        if (e.value is List && (e.value! as List).isNotEmpty) e.key: e.value,
    };
    final layers = ink['layers'];
    if (pages.isEmpty && layers == null) return null;
    return stamps.toSync({
      ...ink,
      if (layers is List) 'layers': layersForSync(layers),
    });
  }

  /// The names of the shared layers, by id, top first.
  late final Map<String, String> sharedLayers = {
    for (final l in AnnotationLayer.listFromJson(docs.read('prefs')?['layers']))
      '${l.id}': l.name,
  };

  Future<Map<String, Object?>?> _track(Score s, Map<String, Object?>? t) async {
    final path = t?['path'] as String?;
    if (t == null || path == null) return null;
    final file = await _file(s, ScoreSection.audio, path);
    return {
      for (final e in t.entries)
        if (e.key != 'path') e.key: e.value,
      'file': ?file?.toJson(),
    };
  }
}
