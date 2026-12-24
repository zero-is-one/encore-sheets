import 'dart:convert';

import '../../reader/annotation/ink/ink_json.dart';
import '../../reader/annotation/ink/ink_model.dart';
import '../../reader/annotation/stamps/carried_images.dart';
import '../../reader/annotation/stamps/custom_stamps.dart';
import '../../reader/annotation/stamps/stamp_catalog.dart';
import '../../reader/annotation/stamps/stamp_images.dart';
import '../engine/sent_with_ink.dart' show syncStampPrefix;
import '../model/canonical.dart';

/// Custom stamps between devices. Each device numbers its own stamps
/// ("mine:3"), so annotations sent elsewhere name a custom stamp by its
/// content instead ("cs-…", the same everywhere), and carry it whole: its
/// name, ink and pictures. A device that receives one it doesn't have
/// adds it under a new number of its own. Pictures in placed stamps go the
/// same way, named by their content (see [carriedImageId]).
class StampMapper {
  /// Maps this device's stamps, or with [doc] those of a saved
  /// `stamps.json` (a backup's).
  StampMapper({this.doc});

  /// A saved `stamps.json` to map instead of this device's stamps.
  final Map<String, Object?>? doc;

  /// Local id → sync id, and sync id → local id, filled as needed.
  final Map<String, String> _toSync = {};
  final Map<String, String> _toLocal = {};
  final Map<String, Map<String, Object?>> _exports = {};

  /// Stamps named in what [toSync] turned out, by sync id.
  final Map<String, Map<String, Object?>> used = {};

  bool _indexed = false;

  void _index() {
    if (_indexed) return;
    _indexed = true;
    final doc = this.doc ?? CustomStamps.shared.toJson();
    for (final MapEntry(key: local, value: json) in exportsOf(doc).entries) {
      final id = syncIdOf(json);
      _toSync[local] = id;
      _toLocal.putIfAbsent(id, () => local);
      _exports[id] = json;
    }
  }

  /// Annotation JSON [ink] with its custom stamps named by sync id.
  Object? toSync(Object? ink) => mapStampIds(ink, (t) {
    if (t.startsWith(imagePrefix)) return _imageToSync(t);
    if (!t.startsWith(minePrefix)) return t;
    _index();
    final id = _toSync[t];
    if (id == null) return t;
    used[id] = _exports[id]!;
    return id;
  });

  /// Annotation JSON [ink] (as sent) with its custom stamps named by local
  /// id, adding those this device doesn't have from [incoming].
  Object? toLocal(Object? ink, Map<String, Map<String, Object?>> incoming) =>
      mapStampIds(ink, (t) {
        if (t.startsWith(carriedImagePrefix)) return _imageToLocal(t, incoming);
        if (!t.startsWith(syncStampPrefix)) return t;
        _index();
        if (_toLocal[t] case final local?) return local;
        final json = incoming[t];
        if (json == null) return t;
        final s = _adopt(json);
        _toLocal[t] = s.id;
        _toSync[s.id] = t;
        return s.id;
      });

  /// Picture [t] of a placed stamp (`img:3`), named by its content; as it
  /// is when there's no such picture.
  String _imageToSync(String t) {
    if (_toSync[t] case final id?) return id;
    final String id;
    final Map<String, Object?> json;
    if (doc case final doc?) {
      final all = (doc['images'] as Map?)?['all'] as Map?;
      final saved = all?[t.substring(imagePrefix.length)] as Map?;
      if (saved == null) return t;
      json = saved.cast();
      id = carriedImageId(json);
    } else {
      final image = StampImages.shared.forId(t);
      if (image == null) return t;
      json = image.toJson();
      id = image.carriedId;
    }
    used[id] = json;
    return _toSync[t] = id;
  }

  /// The picture sent as [t], under this device's number for it, added from
  /// [incoming] if it isn't here.
  String _imageToLocal(String t, Map<String, Map<String, Object?>> incoming) {
    if (_toLocal[t] case final local?) return local;
    final local =
        CustomStamps.shared.adoptImages({t: ?incoming[t]})[t] ??
        StampImages.shared.idOf(t);
    if (local == null) return t;
    return _toLocal[t] = local;
  }

  CustomStamp _adopt(Map<String, Object?> json) {
    final images = ((json['images'] as Map?) ?? const {})
        .cast<String, Object?>();
    final local = <String, String>{};
    for (final e in images.entries) {
      final m = (e.value! as Map).cast<String, Object?>();
      local['$imagePrefix@${e.key}'] = StampImages.shared.add(
        base64Decode(m['png']! as String),
        (m['aspect'] as num? ?? 1).toDouble(),
        tint: m['tint'] != false,
      );
    }
    final ink = mapStampIds(json['ink'], (t) => local[t] ?? t);
    final read = <int, List<InkItem>>{};
    inkFromJson(read, ((ink as Map?) ?? const {}).cast());
    return CustomStamps.shared.adopt(
      json['name'] as String? ?? 'Stamp',
      read[0] ?? const [],
      keepColours: json['keep'] == true,
    );
  }
}

/// Each stamp of a `stamps.json` document whole, by its local id: its
/// name, ink and the pictures it draws (named by content, `img:@<hash>`).
Map<String, Map<String, Object?>> exportsOf(Map<String, Object?> doc) {
  final all = (((doc['images'] as Map?)?['all'] as Map?) ?? const {})
      .cast<String, Object?>();
  return {
    for (final m in (doc['stamps'] as List?) ?? const [])
      if (m is Map && m['id'] is String)
        m['id']! as String: _export(m.cast(), all),
  };
}

Map<String, Object?> _export(
  Map<String, Object?> stamp,
  Map<String, Object?> images,
) {
  final used = <String, Map<String, Object?>>{};
  final ink = mapStampIds(stamp['ink'], (t) {
    if (!t.startsWith(imagePrefix)) return t;
    final img = (images[t.substring(imagePrefix.length)] as Map?)
        ?.cast<String, Object?>();
    if (img == null) return t;
    final key = contentKey(img['png']).substring(0, 16);
    used[key] = {
      'png': img['png'],
      'aspect': img['aspect'],
      'tint': img['tint'] != false,
    };
    return '$imagePrefix@$key';
  });
  return {
    'name': stamp['name'] ?? 'Stamp',
    if (stamp['keep'] == true) 'keep': true,
    'ink': ink,
    'images': used,
  };
}

/// The sync id of an exported stamp: its content's fingerprint (the name
/// left out, so renaming a stamp doesn't make it another).
String syncIdOf(Map<String, Object?> exported) =>
    '$syncStampPrefix${contentKey({...exported}..remove('name')).substring(0, 16)}';
