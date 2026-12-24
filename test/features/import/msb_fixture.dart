import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:sqlite3/sqlite3.dart';

/// Builds MobileSheets-style backups for tests, from scratch: a library
/// database with the tables the import reads, and the backup file around
/// it. Nothing here comes from a real backup.
class MsbFixture {
  MsbFixture(this.dir) {
    db = sqlite3.open(_dbPath);
    db.execute(_schema);
  }

  final Directory dir;
  late final Database db;
  String get _dbPath => '${dir.path}${Platform.pathSeparator}fixture.db';

  /// Each song's stored files, in slot order: bytes, or null for "same
  /// as an earlier copy" / "not in the backup".
  final _slots = <int, List<Uint8List?>>{};
  final _stamps = <String, Uint8List>{};
  var _id = 0;

  int _next() => ++_id;

  int song(
    String title, {
    String keywords = '',
    int stars = 0,
    int difficulty = 0,
    int duration = 0,
    int? id,
  }) {
    id ??= _next();
    db.execute(
      'INSERT INTO Songs (Id, Title, Keywords, Stars, Difficulty, Duration) '
      'VALUES (?, ?, ?, ?, ?, ?)',
      [id, title, keywords, stars, difficulty, duration],
    );
    _slots[id] = [];
    return id;
  }

  /// Adds a file to [songId]; [bytes] null stores no copy (shared with
  /// an earlier slot of the same [path], or missing).
  int file(
    int songId,
    String path, {
    Uint8List? bytes,
    int type = 1,
    String pageOrder = '',
    int pages = 0,
  }) {
    final id = _next();
    db.execute(
      'INSERT INTO Files (Id, SongId, Path, Type, Source, PageOrder, '
      "Password, SourceFilePageCount) VALUES (?, ?, ?, ?, 0, ?, '', ?)",
      [id, songId, path, type, pageOrder, pages],
    );
    _slots[songId]!.add(bytes);
    return id;
  }

  void audio(int songId, String path, Uint8List bytes, {String title = ''}) {
    db.execute(
      'INSERT INTO AudioFiles (Id, SongId, Title, File, FileSource, '
      'APosition, BPosition, ABEnabled, TempoSpeed, PitchShift) '
      'VALUES (?, ?, ?, ?, 0, 1000, 5000, 1, 0.75, 2)',
      [_next(), songId, title, path],
    );
    _slots[songId]!.add(bytes);
  }

  void group(
    String table,
    String join,
    String key,
    String name,
    List<int> songs,
  ) {
    final id = _next();
    db.execute('INSERT INTO "$table" (Id, Name) VALUES (?, ?)', [id, name]);
    for (final s in songs) {
      db.execute('INSERT INTO "$join" (Id, "$key", SongId) VALUES (?, ?, ?)', [
        _next(),
        id,
        s,
      ]);
    }
  }

  void field(
    String table,
    String column,
    String join,
    String key,
    int songId,
    String value,
  ) {
    final id = _next();
    db.execute('INSERT INTO "$table" (Id, "$column") VALUES (?, ?)', [
      id,
      value,
    ]);
    db.execute('INSERT INTO "$join" (Id, SongId, "$key") VALUES (?, ?, ?)', [
      _next(),
      songId,
      id,
    ]);
  }

  void bookmark(int songId, String name, int page) => db.execute(
    'INSERT INTO Bookmarks (Id, SongId, Name, PageNum) VALUES (?, ?, ?, ?)',
    [_next(), songId, name, page],
  );

  void crop(int songId, int page, List<num> ltrb, {int rotation = 0}) =>
      db.execute(
        'INSERT INTO Crop (Id, SongId, Page, Left, Top, Right, Bottom, '
        'Rotation) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        [_next(), songId, page, ...ltrb, rotation],
      );

  /// A mark: its base row and points; returns its id.
  int mark(
    int songId,
    int page,
    int type,
    List<double> points, {
    int layer = 0,
  }) {
    final id = _next();
    db.execute(
      'INSERT INTO AnnotationsBase (Id, SongId, Page, Type, Opacity, Zoom, '
      'ZoomY, Version, SourcePageWidth, SourcePageHeight, Layer) '
      'VALUES (?, ?, ?, ?, 100, 1, 1, 3, 612, 792, ?)',
      [id, songId, page, type, layer],
    );
    final b = ByteData(points.length * 8);
    for (final (i, v) in points.indexed) {
      b.setFloat64(i * 8, v, Endian.little);
    }
    db.execute(
      'INSERT INTO AnnotationPoints (Id, AnnotationId, Points) VALUES (?, ?, ?)',
      [_next(), id, b.buffer.asUint8List()],
    );
    return id;
  }

  void draw(
    int base, {
    int color = -16777216,
    int fill = 0,
    double width = 2,
    int mode = 0,
    int pen = 1,
  }) => db.execute(
    'INSERT INTO DrawAnnotations (Id, BaseId, LineColor, FillColor, '
    'LineWidth, DrawMode, PenMode) VALUES (?, ?, ?, ?, ?, ?, ?)',
    [_next(), base, color, fill, width, mode, pen],
  );

  void text(int base, String text, {double size = 20}) => db.execute(
    'INSERT INTO TextboxAnnotations (Id, BaseId, Text, TextColor, FontFamily, '
    'FontSize, FontStyle, FillColor, BorderColor, TextAlign, HasBorder, '
    'BorderWidth, AutoSize, LineSpacing) '
    'VALUES (?, ?, ?, -65536, 3, ?, 1, 0, 0, 0, 0, 1, 1, 1)',
    [_next(), base, text, size],
  );

  void stamp(int base, {String symbol = '', String file = '', int font = 1}) =>
      db.execute(
        'INSERT INTO StampAnnotations (Id, BaseId, Type, Size, FilePath, '
        'Color, Font, Symbol) VALUES (?, ?, ?, 24, ?, 0, ?, ?)',
        [_next(), base, file.isEmpty ? 2 : 0, file, font, symbol],
      );

  void layer(
    int songId,
    int page,
    String name, {
    int index = 0,
    bool visible = true,
  }) => db.execute(
    'INSERT INTO Layers (Id, SongId, Page, LayerIndex, Name, Visible) '
    'VALUES (?, ?, ?, ?, ?, ?)',
    [_next(), songId, page, index, name, visible ? 1 : 0],
  );

  void customStamp(String name, Uint8List png) => _stamps[name] = png;

  /// Writes the backup in format [version] (1–5) and returns its path.
  String write({int version = 5, String name = 'fixture.msb'}) {
    db.close();
    final out = BytesBuilder();
    void i32(int v) =>
        out.add((ByteData(4)..setInt32(0, v)).buffer.asUint8List());
    void i64(int v) =>
        out.add((ByteData(8)..setInt64(0, v)).buffer.asUint8List());
    void utf(String s) {
      final b = utf8.encode(s);
      out.add((ByteData(2)..setUint16(0, b.length)).buffer.asUint8List());
      out.add(b);
    }

    void blob(List<int>? b) {
      i64(b?.length ?? 0);
      if (b != null) out.add(b);
    }

    i32(1234567890 + version);
    if (version >= 3) {
      i32(1);
      utf('default');
      blob(
        utf8.encode(
          '<map><string name="storage_dir">/sdcard/Sheets</string></map>',
        ),
      );
    }
    if (version >= 4) blob(null);
    if (version >= 5) {
      blob(null);
      blob(null);
      i32(_stamps.length);
      for (final MapEntry(:key, :value) in _stamps.entries) {
        utf('stamps/$key');
        blob(value);
      }
    }
    blob(File(_dbPath).readAsBytesSync());
    for (final MapEntry(key: id, value: slots) in _slots.entries) {
      if (version >= 2) i64(0x11DEDA2C5161659C);
      i64(id);
      for (final s in slots) {
        blob(s);
      }
    }
    if (version >= 2) i64(-1);
    final path = '${dir.path}${Platform.pathSeparator}$name';
    File(path).writeAsBytesSync(out.toBytes());
    return path;
  }
}

/// A PDF of [pages] Letter pages, each showing its number.
Future<Uint8List> fixturePdf(int pages, {String label = 'Page'}) {
  final doc = pw.Document();
  for (var i = 1; i <= pages; i++) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.letter,
        build: (_) => pw.Center(child: pw.Text('$label $i')),
      ),
    );
  }
  return doc.save();
}

/// A PDF that asks for a password: its key matches none, not even an
/// empty one.
Uint8List lockedPdf() {
  final key = 'A' * 32;
  final out = StringBuffer('%PDF-1.4\n');
  final at = <int>[];
  for (final (i, body) in [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] >>',
    '<< /Filter /Standard /V 1 /R 2 /O ($key) /U ($key) /P -4 >>',
  ].indexed) {
    at.add(out.length);
    out.write('${i + 1} 0 obj\n$body\nendobj\n');
  }
  final xref = out.length;
  out.write('xref\n0 5\n0000000000 65535 f \n');
  for (final o in at) {
    out.write('${'$o'.padLeft(10, '0')} 00000 n \n');
  }
  out.write(
    'trailer\n<< /Size 5 /Root 1 0 R /Encrypt 4 0 R '
    '/ID [($key) ($key)] >>\nstartxref\n$xref\n%%EOF\n',
  );
  return Uint8List.fromList(out.toString().codeUnits);
}

const _schema = '''
CREATE TABLE Songs (Id INTEGER PRIMARY KEY, Title TEXT, Keywords TEXT,
  Stars INTEGER, Difficulty INTEGER, Duration INTEGER);
CREATE TABLE Files (Id INTEGER PRIMARY KEY, SongId INTEGER, Path TEXT,
  Type INTEGER, Source INTEGER, PageOrder TEXT, Password TEXT,
  SourceFilePageCount INTEGER);
CREATE TABLE AudioFiles (Id INTEGER PRIMARY KEY, SongId INTEGER, Title TEXT,
  File TEXT, FileSource INTEGER, APosition INTEGER, BPosition INTEGER,
  ABEnabled INTEGER, TempoSpeed REAL, PitchShift REAL);
CREATE TABLE Setlists (Id INTEGER PRIMARY KEY, Name TEXT);
CREATE TABLE SetlistSong (Id INTEGER PRIMARY KEY, SetlistId INTEGER, SongId INTEGER);
CREATE TABLE Collections (Id INTEGER PRIMARY KEY, Name TEXT);
CREATE TABLE CollectionSong (Id INTEGER PRIMARY KEY, CollectionId INTEGER, SongId INTEGER);
CREATE TABLE Genres (Id INTEGER PRIMARY KEY, Type TEXT);
CREATE TABLE GenresSongs (Id INTEGER PRIMARY KEY, SongId INTEGER, GenreId INTEGER);
CREATE TABLE Composer (Id INTEGER PRIMARY KEY, Name TEXT);
CREATE TABLE ComposerSongs (Id INTEGER PRIMARY KEY, SongId INTEGER, ComposerId INTEGER);
CREATE TABLE Artists (Id INTEGER PRIMARY KEY, Name TEXT);
CREATE TABLE ArtistsSongs (Id INTEGER PRIMARY KEY, SongId INTEGER, ArtistId INTEGER);
CREATE TABLE Signature (Id INTEGER PRIMARY KEY, Name TEXT);
CREATE TABLE SignatureSongs (Id INTEGER PRIMARY KEY, SongId INTEGER, SignatureId INTEGER);
CREATE TABLE Tempos (Id INTEGER PRIMARY KEY, SongId INTEGER, Tempo INTEGER, TempoIndex INTEGER);
CREATE TABLE Bookmarks (Id INTEGER PRIMARY KEY, SongId INTEGER, Name TEXT, PageNum INTEGER);
CREATE TABLE Crop (Id INTEGER PRIMARY KEY, SongId INTEGER, Page INTEGER,
  Left INTEGER, Top INTEGER, Right INTEGER, Bottom INTEGER, Rotation INTEGER);
CREATE TABLE AnnotationsBase (Id INTEGER PRIMARY KEY, SongId INTEGER, Page INTEGER,
  Type INTEGER, Opacity INTEGER, Zoom REAL, ZoomY REAL, Version INTEGER,
  SourcePageWidth REAL, SourcePageHeight REAL, Layer INTEGER);
CREATE TABLE AnnotationPoints (Id INTEGER PRIMARY KEY, AnnotationId INTEGER, Points BLOB);
CREATE TABLE DrawAnnotations (Id INTEGER PRIMARY KEY, BaseId INTEGER, LineColor INTEGER,
  FillColor INTEGER, LineWidth REAL, DrawMode INTEGER, PenMode INTEGER);
CREATE TABLE TextboxAnnotations (Id INTEGER PRIMARY KEY, BaseId INTEGER, Text TEXT,
  TextColor INTEGER, FontFamily INTEGER, FontSize REAL, FontStyle INTEGER,
  FillColor INTEGER, BorderColor INTEGER, TextAlign INTEGER, HasBorder INTEGER,
  BorderWidth REAL, AutoSize INTEGER, LineSpacing REAL);
CREATE TABLE StampAnnotations (Id INTEGER PRIMARY KEY, BaseId INTEGER, Type INTEGER,
  Size REAL, FilePath TEXT, Color INTEGER, Font INTEGER, Symbol TEXT);
CREATE TABLE Layers (Id INTEGER PRIMARY KEY, SongId INTEGER, Page INTEGER,
  LayerIndex INTEGER, Name TEXT, Visible INTEGER);
''';
