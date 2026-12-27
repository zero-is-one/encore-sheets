import 'package:flutter/foundation.dart';

import '../storage/app_storage.dart';

/// How a score's PDF got here.
enum PdfOrigin {
  /// A file picked, shared to or dropped on the app.
  file,

  /// A file in a connected cloud account.
  cloud,

  /// A file found in the sync folder.
  syncFolder,

  /// Photos taken with the app's scanner.
  scan,

  /// Blank pages made here.
  paper,

  /// Another app's library backup.
  otherApp,
}

/// Where a score's PDF came from: the file's [name], and for one in a
/// cloud account, where to find it again.
@immutable
class PdfSource {
  const PdfSource({
    required this.origin,
    this.name = '',
    this.at,
    this.from = '',
    this.folder = '',
    this.account = '',
    this.file = '',
    this.size,
    this.modified,
  });

  /// A file called [name], from this device.
  const PdfSource.file(this.name)
    : origin = PdfOrigin.file,
      at = null,
      from = '',
      folder = '',
      account = '',
      file = '',
      size = null,
      modified = null;

  factory PdfSource.fromJson(Map<String, Object?> j) => PdfSource(
    origin:
        PdfOrigin.values.asNameMap()[j['origin'] as String? ?? ''] ??
        PdfOrigin.file,
    name: j['name'] as String? ?? '',
    at: DateTime.tryParse(j['at'] as String? ?? ''),
    from: j['from'] as String? ?? '',
    folder: j['folder'] as String? ?? '',
    account: j['account'] as String? ?? '',
    file: _withoutLogin(j['file'] as String? ?? ''),
    size: j['size'] as int?,
    modified: DateTime.tryParse(j['modified'] as String? ?? ''),
  );

  /// [file] without a login in its address, which earlier versions saved
  /// ("https://name:password@server/…").
  static String _withoutLogin(String file) {
    if (!_mayHaveLogin.hasMatch(file)) return file;
    final uri = Uri.tryParse(file);
    return uri == null || uri.userInfo.isEmpty
        ? file
        : uri.replace(userInfo: '').toString();
  }

  static final _mayHaveLogin = RegExp('^https?://[^/]*@');

  final PdfOrigin origin;

  /// The file's name, with its extension ('' for one made in the app).
  final String name;

  /// When it became the score's PDF.
  final DateTime? at;

  /// [PdfOrigin.cloud]: the `CloudService`'s name. [PdfOrigin.otherApp]:
  /// the `OtherApp`'s.
  final String from;

  /// The folders it was in, as shown ("Lessons › Bach"; '' at the top).
  final String folder;

  /// The cloud account's id on this device, and the file's in it ('' when
  /// it can't be looked up again).
  final String account;
  final String file;

  /// The cloud file's size and date when it was downloaded.
  final int? size;
  final DateTime? modified;

  PdfSource copyWith({DateTime? at, int? size, DateTime? modified}) =>
      PdfSource(
        origin: origin,
        name: name,
        at: at ?? this.at,
        from: from,
        folder: folder,
        account: account,
        file: file,
        size: size ?? this.size,
        modified: modified ?? this.modified,
      );

  @override
  bool operator ==(Object other) =>
      other is PdfSource && mapEquals(toJson(), other.toJson());

  @override
  int get hashCode => Object.hash(origin, name, at, file);

  Map<String, Object?> toJson() => {
    'origin': origin.name,
    if (name.isNotEmpty) 'name': name,
    'at': ?at?.toIso8601String(),
    if (from.isNotEmpty) 'from': from,
    if (folder.isNotEmpty) 'folder': folder,
    if (account.isNotEmpty) 'account': account,
    if (file.isNotEmpty) 'file': file,
    'size': ?size,
    'modified': ?modified?.toIso8601String(),
  };
}

/// Where files on their way into the library came from, by the file
/// (an `XFile`): the cloud browsers say so here, and the import asks.
final fileSources = Expando<PdfSource>('fileSources');

typedef _Entry = ({PdfSource? now, PdfSource? first});

/// Where each score's PDF came from (`pdf-sources.json`, by score uid).
/// Scores added before this was kept have nothing here. It stays on this
/// device and in its backups; sync doesn't carry it.
class PdfSources extends ChangeNotifier {
  PdfSources._();

  static final shared = PdfSources._();

  static const _doc = 'pdf-sources';

  final _all = <String, _Entry>{};

  /// Where the PDF score [uid] has now came from (null: not known).
  PdfSource? of(String uid) => _all[uid]?.now;

  /// Where the PDF it was added with came from (null: not known).
  PdfSource? firstOf(String uid) => _all[uid]?.first;

  /// Score [uid] was just made from [source].
  void added(String uid, PdfSource source) {
    final s = source.at == null ? source.copyWith(at: DateTime.now()) : source;
    _all[uid] = (now: s, first: s);
    _save();
  }

  /// Score [uid] has another PDF now, from [source] (null: not known).
  void replaced(String uid, PdfSource? source) {
    if (of(uid) == source) return;
    _all[uid] = (now: source, first: firstOf(uid));
    _save();
  }

  void remove(String uid) {
    if (_all.remove(uid) != null) _save();
  }

  /// Score [from] is now known as [to].
  void renameUid(String from, String to) {
    final e = _all.remove(from);
    if (e == null) return;
    _all[to] = e;
    _save();
  }

  /// Reads `pdf-sources.json` (at launch, and after a restore).
  void load() {
    _all.clear();
    var changed = false;
    PdfSource? source(Object? j) {
      if (j is! Map) return null;
      final s = PdfSource.fromJson(j.cast());
      if (s.file != (j['file'] ?? '')) changed = true;
      return s;
    }

    for (final MapEntry(:key, :value)
        in (AppStorage.read(_doc) ?? const {}).entries) {
      if (value is! Map) continue;
      final now = source(value['now']);
      _all[key] = (
        now: now,
        first: value['same'] == true ? now : source(value['first']),
      );
    }
    // Not left in the file, which backups take along.
    if (changed && !AppStorage.readOnly) return _save();
    notifyListeners();
  }

  void _save() {
    AppStorage.write(_doc, {
      for (final MapEntry(:key, :value) in _all.entries)
        key: {
          'now': ?value.now?.toJson(),
          // Written once while it's the same one, which it mostly is.
          if (value.now != null && value.now == value.first)
            'same': true
          else
            'first': ?value.first?.toJson(),
        },
    });
    notifyListeners();
  }
}
