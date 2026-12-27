import 'package:sqlite3/sqlite3.dart';

import 'msb_file.dart';
import 'msb_model.dart';

/// A MobileSheets library database, opened read-only. Its schema changed
/// over the years, so every table and column is checked before use.
class MsbDatabase {
  MsbDatabase.open(String path)
    : db = sqlite3.open(path, mode: OpenMode.readOnly);

  final Database db;
  final _columns = <String, Set<String>>{};

  void close() => db.close();

  /// [table]'s columns (none: no such table).
  Set<String> columns(String table) => _columns.putIfAbsent(table, () {
    try {
      return {
        for (final r in db.select('PRAGMA table_info("$table")'))
          r['name'] as String,
      };
    } on Object {
      return <String>{};
    }
  });

  bool has(String table, [String? column]) {
    final c = columns(table);
    return column == null ? c.isNotEmpty : c.contains(column);
  }

  /// Rows of [sql], or none when a table it reads is missing.
  List<Row> rows(String sql, [List<Object?> args = const []]) {
    try {
      return db.select(sql, args).toList();
    } on SqliteException {
      return const [];
    }
  }

  /// The slots a song section holds, in the order the backup wrote them:
  /// score files that have a file of their own, then audio tracks that
  /// name one. With [strictAudio], only audio rows whose FileSource is 0 or
  /// 1, for sections the full list doesn't fit.
  List<MsbSlot> slotsOf(int songId, {bool strictAudio = false}) {
    final files = has('Files', 'Source')
        ? rows(
            'SELECT Id, Path FROM Files WHERE SongId = ? AND Type <> 5 '
            'AND Source IN (0, 1) ORDER BY Id',
            [songId],
          )
        : rows('SELECT Id, Path FROM Files WHERE SongId = ? ORDER BY Id', [
            songId,
          ]);
    final audioSource = strictAudio && has('AudioFiles', 'FileSource')
        ? ' AND FileSource IN (0, 1)'
        : '';
    final audio = rows(
      "SELECT Id, File FROM AudioFiles WHERE SongId = ? AND COALESCE(File, '') <> ''"
      '$audioSource ORDER BY Id',
      [songId],
    );
    return [
      for (final r in files)
        (audio: false, rowId: r['Id'] as int, path: '${r['Path'] ?? ''}'),
      for (final r in audio)
        (audio: true, rowId: r['Id'] as int, path: '${r['File'] ?? ''}'),
    ];
  }

  /// The whole library.
  MsLibrary read() {
    final fields = _fields();
    final songs = [
      for (final r in rows('SELECT * FROM Songs ORDER BY Id'))
        _song(r, fields[r['Id'] as int] ?? const {}),
    ];
    return MsLibrary(
      songs: songs,
      setlists: _groups('Setlists', 'SetlistSong', 'SetlistId'),
      collections: _groups('Collections', 'CollectionSong', 'CollectionId'),
    );
  }

  List<MsGroup> _groups(String table, String join, String key) => [
    for (final g in rows('SELECT Id, Name FROM "$table" ORDER BY Id'))
      MsGroup('${g['Name'] ?? ''}'.trim(), [
        for (final s in rows(
          'SELECT SongId FROM "$join" WHERE "$key" = ? ORDER BY Id',
          [g['Id']],
        ))
          s['SongId'] as int,
      ]),
  ];

  /// Each song's values in every grouping, by song id.
  Map<int, Map<MsField, List<String>>> _fields() {
    const tables = {
      MsField.artist: ('Artists', 'Name', 'ArtistsSongs', 'ArtistId'),
      MsField.composer: ('Composer', 'Name', 'ComposerSongs', 'ComposerId'),
      MsField.book: ('Books', 'Title', 'BookSongs', 'BookId'),
      MsField.genre: ('Genres', 'Type', 'GenresSongs', 'GenreId'),
      MsField.key: ('Key', 'Name', 'KeySongs', 'KeyId'),
      MsField.signature: ('Signature', 'Name', 'SignatureSongs', 'SignatureId'),
      MsField.year: ('Years', 'Name', 'YearsSongs', 'YearId'),
      MsField.sourceType: (
        'SourceType',
        'Type',
        'SourceTypeSongs',
        'SourceTypeId',
      ),
      MsField.customGroup: (
        'CustomGroup',
        'Name',
        'CustomGroupSongs',
        'GroupId',
      ),
    };
    final out = <int, Map<MsField, List<String>>>{};
    for (final MapEntry(key: field, value: (table, name, join, key))
        in tables.entries) {
      if (!has(table, name) || !has(join, key)) continue;
      for (final r in rows(
        'SELECT j.SongId AS s, t."$name" AS v FROM "$join" j '
        'JOIN "$table" t ON t.Id = j."$key" ORDER BY j.Id',
      )) {
        final read = '${r['v'] ?? ''}'.trim();
        final value = field == MsField.composer ? _firstNameFirst(read) : read;
        if (value.isEmpty) continue;
        final list = out
            .putIfAbsent(r['s'] as int, () => {})
            .putIfAbsent(field, () => []);
        if (!list.contains(value)) list.add(value);
      }
    }
    // Old libraries kept some fields as text on the song itself.
    const legacy = {
      'Artist': MsField.artist,
      'Composer': MsField.composer,
      'Book': MsField.book,
      'Genre': MsField.genre,
      'Key': MsField.key,
    };
    for (final MapEntry(key: column, value: field) in legacy.entries) {
      if (!has('Songs', column)) continue;
      for (final r in rows('SELECT Id, "$column" AS v FROM Songs')) {
        for (final v in '${r['v'] ?? ''}'.split(',')) {
          final value = v.trim();
          if (value.isEmpty) continue;
          final list = out
              .putIfAbsent(r['Id'] as int, () => {})
              .putIfAbsent(field, () => []);
          if (!list.contains(value)) list.add(value);
        }
      }
    }
    return out;
  }

  MsSong _song(Row r, Map<MsField, List<String>> fields) {
    final id = r['Id'] as int;
    int number(String column) => _int(has('Songs', column) ? r[column] : null);
    return MsSong(
      id: id,
      title: '${r['Title'] ?? ''}'.trim(),
      keywords: has('Songs', 'Keywords') ? '${r['Keywords'] ?? ''}'.trim() : '',
      difficulty: number('Difficulty').clamp(0, 5),
      stars: number('Stars').clamp(0, 5),
      duration: number('Duration').clamp(0, 24 * 3600),
      files: [
        for (final f in rows(
          'SELECT * FROM Files WHERE SongId = ? ORDER BY Id',
          [id],
        ))
          MsFile(
            id: f['Id'] as int,
            path: '${f['Path'] ?? ''}',
            type: has('Files', 'Type')
                ? MsFileType.of(_int(f['Type']))
                : MsFileType.pdf,
            pageOrder: has('Files', 'PageOrder')
                ? '${f['PageOrder'] ?? ''}'
                : '',
            password: has('Files', 'Password') ? '${f['Password'] ?? ''}' : '',
            pageCount: has('Files', 'SourceFilePageCount')
                ? _int(f['SourceFilePageCount'])
                : 0,
          ),
      ],
      audio: [
        for (final a in rows(
          "SELECT * FROM AudioFiles WHERE SongId = ? AND COALESCE(File, '') <> '' ORDER BY Id",
          [id],
        ))
          MsAudio(
            id: a['Id'] as int,
            title: '${a['Title'] ?? ''}'.trim(),
            path: '${a['File']}',
            loopStart: _int(a['APosition']),
            loopEnd: _int(a['BPosition']),
            loopOn: _int(a['ABEnabled']) != 0,
            speed: _double(a['TempoSpeed'], 1),
            pitch: _double(a['PitchShift'], 0),
          ),
      ],
      fields: fields,
      bookmarks: [
        for (final b in rows(
          'SELECT Name, PageNum FROM Bookmarks WHERE SongId = ? ORDER BY Id',
          [id],
        ))
          MsBookmark(
            '${b['Name'] ?? ''}'.trim(),
            _int(b['PageNum']).clamp(0, 1 << 20),
          ),
      ],
      links: [
        for (final l in rows(
          'SELECT * FROM Links WHERE SongId = ? ORDER BY Id',
          [id],
        ))
          MsLink(
            fromPage: _int(l['StartPage']),
            fromX: _double(l['StartPointX'], 0),
            fromY: _double(l['StartPointY'], 0),
            toPage: _int(l['EndPage']),
            toX: _double(l['EndPointX'], 0),
            toY: _double(l['EndPointY'], 0),
          ),
      ],
      crops: {
        for (final c in rows(
          'SELECT * FROM Crop WHERE SongId = ? ORDER BY Id',
          [id],
        ))
          _int(c['Page']): MsCrop(
            _double(c['Left'], 0),
            _double(c['Top'], 0),
            _double(c['Right'], 0),
            _double(c['Bottom'], 0),
            _int(c['Rotation']),
          ),
      },
      notes: [
        for (final n in rows(
          'SELECT Notes FROM SongNotes WHERE SongId = ? ORDER BY Id',
          [id],
        ))
          '${n['Notes'] ?? ''}'.trim(),
      ].where((n) => n.isNotEmpty).join('\n\n'),
      tempo: switch (rows(
        'SELECT Tempo FROM Tempos WHERE SongId = ? ORDER BY TempoIndex, Id LIMIT 1',
        [id],
      )) {
        [final t] when _int(t['Tempo']) > 0 => _int(t['Tempo']),
        _ => null,
      },
      midi: [
        for (final m in rows(
          'SELECT * FROM MIDI WHERE SongId = ? ORDER BY Id',
          [id],
        ))
          MsMidi(
            command: _int(m['CommandType']),
            channel: _int(m['Channel']),
            msb: _int(m['MSB']),
            lsb: _int(m['LSB']),
            value: _int(m['Value']),
            sendMsb: _int(m['SendMSB']) != 0,
            sendLsb: _int(m['SendLSB']) != 0,
            sendValue: has('MIDI', 'SendValue')
                ? _int(m['SendValue']) != 0
                : true,
            label: '${m['Label'] ?? ''}'.trim(),
            sysex: [
              for (final s in rows(
                'SELECT SysexBytes FROM MidiSysex WHERE MidiId = ? ORDER BY Id',
                [m['Id']],
              ))
                ...?(s['SysexBytes'] as List<int>?),
            ],
          ),
      ],
    );
  }
}

int _int(Object? v) => switch (v) {
  final int i => i,
  final double d => d.round(),
  final String s => int.tryParse(s.trim()) ?? 0,
  _ => 0,
};

double _double(Object? v, double fallback) => switch (v) {
  final num n => n.toDouble(),
  final String s => double.tryParse(s.trim()) ?? fallback,
  _ => fallback,
};

/// "Bach, Johann Sebastian" as "Johann Sebastian Bach", and "King, Jr." as
/// "King Jr.": a score's composers are split at commas. Anything else with
/// commas in it (several names, a credit) stays as it is.
String _firstNameFirst(String name) {
  // Years after the name stay after it.
  final m = RegExp(r'^(.*?)(\s*\([^()]*\))?$', dotAll: true).firstMatch(name)!;
  final parts = [for (final p in m[1]!.split(',')) p.trim()];
  if (parts.length < 2 || parts.any((p) => p.isEmpty)) return name;
  final suffix = _afterNames.hasMatch(parts.last)
      ? ' ${parts.removeLast()}'
      : '';
  if (parts.length > 2 || (parts.length == 2 && _notOneName.hasMatch(name))) {
    return name;
  }
  return '${parts.reversed.join(' ')}$suffix${m[2] ?? ''}';
}

final _afterNames = RegExp(r'^(?:jr|sr|ii|iii|iv)\.?$', caseSensitive: false);

final _notOneName = RegExp(
  r'[&/;+]|\b(?:and|arr|arranged|by|trad|traditional|anon|anonymous|edited)\b'
  r'|\bed\.',
  caseSensitive: false,
);
