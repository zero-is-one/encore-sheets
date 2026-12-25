import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/cloud/oauth/oauth.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_files.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_folder.dart';
import 'package:encore_sheets/features/sync/cloud/google_sync_drive.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _folderMime = 'application/vnd.google-apps.folder';

/// A small in-memory Drive answering the v3 requests the driver sends.
class _FakeDrive {
  final files = <String, Map<String, Object?>>{
    'root': {'id': 'root', 'name': 'My Drive', 'mimeType': _folderMime},
  };
  final bytes = <String, List<int>>{};
  final requests = <http.Request>[];
  var _next = 0;
  var _rev = 0;

  /// Items per page of a listing.
  int pageSize = 1000;

  /// Answers 401 to everything with this token.
  String badToken = 'old';

  /// Statuses to answer the next requests with, before any real answer.
  final failures = <int>[];
  String failReason = 'x';

  String add(String parent, String name, {bool folder = false, String? data}) {
    final id = 'f${_next++}';
    files[id] = {
      'id': id,
      'name': name,
      'mimeType': folder ? _folderMime : 'application/pdf',
      'parents': [parent],
      if (!folder) 'headRevisionId': 'r${_rev++}',
      if (!folder) 'size': '${data?.length ?? 0}',
      'modifiedTime': '2026-12-01T10:00:00.000Z',
    };
    if (data != null) bytes[id] = utf8.encode(data);
    return id;
  }

  void setRev(String id) => files[id]!['headRevisionId'] = 'r${_rev++}';

  late final client = MockClient(_handle);

  http.Response _j(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Future<http.Response> _handle(http.Request r) async {
    requests.add(r);
    if (r.url.host == 'oauth2.example.com') {
      return _j({'access_token': 'new', 'expires_in': 3600});
    }
    if (r.headers['Authorization'] == 'Bearer $badToken') {
      return _j({
        'error': {'code': 401},
      }, 401);
    }
    if (failures.isNotEmpty) {
      return _j({
        'error': {
          'errors': [
            {'reason': failReason},
          ],
        },
      }, failures.removeAt(0));
    }
    final segs = r.url.pathSegments;
    final upload = segs.first == 'upload';
    final id = segs.last == 'files' ? null : segs.last;
    final q = r.url.queryParameters;
    if (r.url.path.startsWith('/session/')) return _chunk(r);
    if (upload && q['uploadType'] == 'resumable') {
      final meta = jsonDecode(r.body) as Map;
      final target =
          id ??
          add(
            (meta['parents'] as List).first as String,
            meta['name'] as String,
          );
      return http.Response(
        '',
        200,
        headers: {'location': 'https://www.googleapis.com/session/$target'},
      );
    }
    if (upload) {
      final parts = _multipart(r);
      final meta = jsonDecode(parts.$1) as Map;
      final target =
          id ??
          add(
            (meta['parents'] as List).first as String,
            meta['name'] as String,
          );
      bytes[target] = parts.$2;
      setRev(target);
      return _j(files[target]!);
    }
    if (r.method == 'GET' && id == null) return _list(q);
    if (r.method == 'POST' && id == null) {
      final meta = jsonDecode(r.body) as Map;
      final nid = add(
        (meta['parents'] as List).first as String,
        meta['name'] as String,
        folder: meta['mimeType'] == _folderMime,
      );
      return _j({'id': nid});
    }
    final f = files[id];
    if (f == null) {
      return _j({
        'error': {'code': 404},
      }, 404);
    }
    switch (r.method) {
      case 'GET':
        if (q['alt'] == 'media') return http.Response.bytes(bytes[id]!, 200);
        return _j(f);
      case 'DELETE':
        files.remove(id);
        return http.Response('', 204);
      case 'PATCH':
        final meta = jsonDecode(r.body) as Map;
        if (meta['name'] != null) f['name'] = meta['name'];
        if (q['addParents'] != null) f['parents'] = [q['addParents']];
        return _j({'id': id});
    }
    return http.Response('', 400);
  }

  http.Response _list(Map<String, String> q) {
    final query = q['q']!;
    final parent = RegExp(r"^'([^']+)' in parents").firstMatch(query)![1];
    final name = RegExp(r"name='((?:[^'\\]|\\.)*)'").firstMatch(query)?[1];
    final hits = [
      for (final f in files.values)
        if ((f['parents'] as List?)?.contains(parent) ?? false)
          if (name == null || f['name'] == name.replaceAll(r"\'", "'"))
            if (!query.contains("mimeType = '") || f['mimeType'] == _folderMime)
              if (!query.contains("mimeType != '") ||
                  f['mimeType'] != _folderMime)
                f,
    ];
    final start = int.tryParse(q['pageToken'] ?? '') ?? 0;
    final end = (start + pageSize).clamp(0, hits.length);
    return _j({
      'files': hits.sublist(start, end),
      if (end < hits.length) 'nextPageToken': '$end',
    });
  }

  (String, List<int>) _multipart(http.Request r) {
    final b = RegExp('boundary=(.+)')
        .firstMatch(r.headers['Content-Type']!)![1];
    final text = latin1.decode(r.bodyBytes);
    final parts = text.split('--$b');
    String body(String p) =>
        p.substring(p.indexOf('\r\n\r\n') + 4, p.length - 2);
    return (body(parts[1]), latin1.encode(body(parts[2])));
  }

  final received = <String, List<int>>{};

  /// Whether piece [n] (from 0) of a resumable upload fails.
  bool Function(int n) losesPiece = (_) => false;
  int pieces = 0;

  http.Response _chunk(http.Request r) {
    final id = r.url.pathSegments.last;
    if (r.headers['Content-Range']!.startsWith('bytes */')) {
      final has = received[id]?.length ?? 0;
      return http.Response(
        '',
        308,
        headers: {if (has > 0) 'range': 'bytes=0-${has - 1}'},
      );
    }
    if (pieces > 100) throw StateError('Never ends');
    if (losesPiece(pieces++)) return http.Response('', 503);
    final m = RegExp(r'bytes (\d+)-(\d+)/(\d+)')
        .firstMatch(r.headers['Content-Range']!)!;
    final got = received.putIfAbsent(id, () => []);
    expect(int.parse(m[1]!), got.length);
    got.addAll(r.bodyBytes);
    if (int.parse(m[2]!) + 1 < int.parse(m[3]!)) {
      return http.Response(
        '',
        308,
        headers: {'range': 'bytes=0-${got.length - 1}'},
      );
    }
    bytes[id] = got;
    setRev(id);
    return _j(files[id]!);
  }
}

void main() {
  late Directory tmp;
  late _FakeDrive drive;
  late OAuthTokenStore tokens;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('google_sync');
    await AppStorage.init(dir: tmp);
    SecretStore.fake = {};
    drive = _FakeDrive();
    final accounts = CloudAccounts.load();
    final account = await accounts.add(
      service: CloudService.googleDrive,
      name: 'anna@example.com',
      secret: jsonEncode(
        OAuthTokens(
          access: 'old',
          refresh: 'refresh',
          expires: DateTime.now().toUtc().add(const Duration(hours: 1)),
        ).toJson(),
      ),
    );
    tokens = OAuthTokenStore(
      accounts,
      account,
      config: OAuthConfig(
        authorize: Uri.parse('https://oauth2.example.com/auth'),
        token: Uri.parse('https://oauth2.example.com/token'),
        clientId: 'id',
        scopes: const [],
        mobileRedirect: Uri.parse('encore://x'),
      ),
      client: drive.client,
    );
  });

  tearDown(() async {
    AppStorage.reset();
    SecretStore.fake = null;
    await tmp.delete(recursive: true);
  });

  GoogleSyncDrive sync({String folder = '/Encore Sync', String id = ''}) =>
      GoogleSyncDrive(
        tokens: tokens,
        folder: folder,
        folderId: id,
        client: drive.client,
        retryDelay: Duration.zero,
        chunkSize: 4,
        smallFile: 8,
      );

  test('prepare makes the folder path once, then finds it', () async {
    final s = sync(folder: '/Music/Encore Sync');
    expect(await s.prepare(), isTrue);
    final music = drive.files.values.singleWhere((f) => f['name'] == 'Music');
    final enc = drive.files.values.singleWhere(
      (f) => f['name'] == 'Encore Sync',
    );
    expect(enc['parents'], [music['id']]);
    expect(s.resolvedFolderId, enc['id']);
    expect(await sync(folder: '/Music/Encore Sync').prepare(), isFalse);
    expect(drive.files.length, 3);
  });

  test('prepare uses a given folder id, and remakes a gone one', () async {
    final id = drive.add('root', 'Picked', folder: true);
    expect(await sync(id: id).prepare(), isFalse);
    final gone = sync(id: 'nope');
    expect(await gone.prepare(), isTrue);
    expect(gone.resolvedFolderId, isNot('nope'));
  });

  test('a missing folder is reported', () async {
    await expectLater(
      sync().listAll(),
      throwsA(
        isA<DriveError>().having(
          (e) => e.problem,
          'problem',
          DriveProblem.missingFolder,
        ),
      ),
    );
  });

  test('listAll pages and goes into subfolders', () async {
    drive.pageSize = 2;
    final root = drive.add('root', 'Encore Sync', folder: true);
    drive.add(root, 'library.json', data: '{}');
    drive.add(root, 'a.pdf', data: 'aaa');
    final scores = drive.add(root, 'scores', folder: true);
    drive.add(scores, 'b.pdf', data: 'bb');
    drive.add(scores, 'c.pdf', data: 'c');
    final deep = drive.add(scores, 'deep', folder: true);
    drive.add(deep, 'd.pdf', data: 'dddd');
    final all = await sync().listAll();
    expect(all.map((i) => i.path).toSet(), {
      'library.json',
      'a.pdf',
      'scores/b.pdf',
      'scores/c.pdf',
      'scores/deep/d.pdf',
    });
    final d = all.singleWhere((i) => i.name == 'd.pdf');
    expect(d.size, 4);
    expect(d.rev, startsWith('r'));
    expect(d.modified, DateTime.utc(2026, 12, 1, 10));
    expect(
      drive.requests.where((r) => r.url.queryParameters['pageToken'] != null),
      isNotEmpty,
    );
  });

  test(
    'write makes folders, reads back, and conflicts on a changed rev',
    () async {
      final s = sync();
      await s.prepare();
      final rev = await s.write(
        'scores/x.json',
        Uint8List.fromList(utf8.encode('one')),
        ifRev: '',
      );
      final got = await s.read('scores/x.json');
      expect(utf8.decode(got!.bytes), 'one');
      expect(got.rev, rev);
      expect((await s.stat('scores/x.json'))!.rev, rev);

      // Already there: '' conflicts.
      await expectLater(
        s.write('scores/x.json', Uint8List(1), ifRev: ''),
        throwsA(isA<DriveConflict>()),
      );
      // Another device changes it.
      final id = drive.files.values.singleWhere((f) => f['name'] == 'x.json');
      drive.setRev(id['id']! as String);
      await expectLater(
        s.write('scores/x.json', Uint8List(1), ifRev: rev),
        throwsA(isA<DriveConflict>()),
      );
      final rev2 = await s.write(
        'scores/x.json',
        Uint8List.fromList(utf8.encode('two')),
        ifRev: id['headRevisionId']! as String,
      );
      expect(rev2, isNot(rev));
      expect(utf8.decode((await s.read('scores/x.json'))!.bytes), 'two');
      expect(
        drive.files.values.where((f) => f['name'] == 'x.json'),
        hasLength(1),
      );
      expect(await s.read('scores/none.json'), isNull);
    },
  );

  test('upload streams a big file in pieces, download writes it', () async {
    final s = sync();
    await s.prepare();
    final src = File('${tmp.path}/big.pdf')..writeAsStringSync('0123456789');
    final rev = await s.upload('scores/big.pdf', src);
    final id = drive.files.values.singleWhere((f) => f['name'] == 'big.pdf');
    expect(utf8.decode(drive.bytes[id['id']]!), '0123456789');
    expect(rev, id['headRevisionId']);
    final chunks = drive.requests.where(
      (r) => r.url.path.startsWith('/session/'),
    );
    expect(chunks.map((r) => r.bodyBytes.length), [4, 4, 2]);

    // Small: one request, replacing the file in place.
    src.writeAsStringSync('small');
    await s.upload('scores/big.pdf', src);
    expect(utf8.decode(drive.bytes[id['id']]!), 'small');

    final dest = File('${tmp.path}/out.pdf');
    await s.download('scores/big.pdf', dest);
    expect(dest.readAsStringSync(), 'small');
  });

  test('an upload whose pieces keep failing is given up', () async {
    final s = sync();
    await s.prepare();
    final src = File('${tmp.path}/big.pdf')..writeAsStringSync('0123456789');
    drive.losesPiece = (n) => n > 0;
    await expectLater(
      s.upload('scores/big.pdf', src),
      throwsA(isA<DriveError>().having((e) => e.status, 'status', 503)),
    );
    expect(drive.pieces, 5);
  });

  test('an upload goes on from what arrived, however often pieces fail '
      'in between', () async {
    final s = sync();
    await s.prepare();
    final src = File('${tmp.path}/big.pdf')
      ..writeAsStringSync('0123456789' * 4);
    drive.losesPiece = (n) => n % 3 != 0;
    await s.upload('scores/big.pdf', src);
    expect(utf8.decode(drive.bytes.values.single), '0123456789' * 4);
  });

  test('a connection lost halfway an answer is being offline', () async {
    final s = GoogleSyncDrive(
      tokens: tokens,
      folder: '/Encore Sync',
      client: MockClient.streaming((r, _) async {
        Stream<List<int>> body() async* {
          yield [1, 2, 3];
          throw http.ClientException('Connection closed', r.url);
        }

        return http.StreamedResponse(body(), 200);
      }),
      retryDelay: Duration.zero,
    );
    await expectLater(
      s.prepare(),
      throwsA(
        isA<DriveError>().having(
          (e) => e.problem,
          'problem',
          DriveProblem.unreachable,
        ),
      ),
    );
  });

  test('delete: a missing file is fine', () async {
    final s = sync();
    await s.prepare();
    await s.write('a.json', Uint8List(1));
    await s.delete('a.json');
    expect(await s.stat('a.json'), isNull);
    await s.delete('a.json');
    await s.delete('nowhere/b.json');
  });

  test('delete leaves another file of the same name', () async {
    final s = sync(folder: '/Sync');
    await s.prepare();
    final dir = s.resolvedFolderId;
    drive
      ..add(dir, 'Sonata.pdf', data: 'mine')
      ..add(dir, 'Sonata.pdf', data: 'another scan');
    final first = (await s.read('Sonata.pdf'))!.bytes;
    await s.delete('Sonata.pdf');
    final left = (await s.read('Sonata.pdf'))!.bytes;
    expect({utf8.decode(first), utf8.decode(left)}, {'mine', 'another scan'});
  });

  test('deleteAll takes the twins of a file sent twice, no folder', () async {
    final s = sync(folder: '/Sync');
    await s.prepare();
    final dir = s.resolvedFolderId;
    drive
      ..add(dir, 'copy.json', data: 'a')
      ..add(dir, 'copy.json', data: 'a')
      ..add(dir, 'copy.json', folder: true)
      ..add(dir, 'other.json', data: 'b');
    await s.deleteAll('copy.json');
    expect(await s.stat('copy.json'), isNull);
    expect(
      [
        for (final f in drive.files.values)
          if ((f['parents'] as List?)?.contains(dir) ?? false)
            (f['name'], f['mimeType'] == _folderMime),
      ],
      [('copy.json', true), ('other.json', false)],
    );
  });

  group('tidying only deletes the file it looked at', () {
    late GoogleSyncDrive s;
    late String dir;
    late String mine;
    const path = 'scores/Sonata (3f2a91c0).pdf';
    const name = 'Sonata (3f2a91c0).pdf';
    setUp(() async {
      s = sync(folder: '/Sync');
      await s.prepare();
      dir = drive.add(s.resolvedFolderId, 'scores', folder: true);
    });

    /// Tidies a folder with only the PDF [mine], which no score has now;
    /// [asked]: as the folder is asked whether it's still ours.
    Future<CloudFiles> tidy([void Function()? asked]) async {
      final rev = drive.files[mine]!['headRevisionId']! as String;
      final files = CloudFiles(
        s,
        FolderIndex({'h': IndexEntry(path: path, size: 4, rev: rev)}),
      );
      await files.tidy({}, () async {
        asked?.call();
        return true;
      }, (_, _) {});
      return files;
    }

    test('beside an older folder of that name', () async {
      final folder = drive.add(dir, name, folder: true);
      final inside = drive.add(folder, 'other.pdf', data: 'other');
      mine = drive.add(dir, name, data: 'mine');
      await tidy();
      expect(drive.files.keys, containsAll([folder, inside]));
      expect(drive.files.keys, isNot(contains(mine)));
    });

    for (final (what, act) in <(String, void Function(String id))>[
      ('renamed', (id) => drive.files[id]!['name'] = 'Mine.pdf'),
      ('moved away', (id) => drive.files[id]!['parents'] = ['elsewhere']),
      ('replaced', (id) => drive.setRev(id)),
    ]) {
      test('$what meanwhile, with another of that name', () async {
        mine = drive.add(dir, name, data: 'mine');
        final other = drive.add(dir, name, data: 'another scan');
        await tidy(() => act(mine));
        expect(drive.files.keys, containsAll([mine, other]));
      });
    }

    test('and not another at the place a new file goes to', () async {
      final folder = drive.add(dir, name, folder: true);
      final other = drive.add(dir, name, data: 'another scan');
      mine = drive.add(dir, 'Sonata (3f2a91c0) ~abcdef01.pdf', data: 'mine');
      final index = FolderIndex({
        'h': IndexEntry(
          path: 'scores/Sonata (3f2a91c0) ~abcdef01.pdf',
          size: 4,
          rev: drive.files[mine]!['headRevisionId']! as String,
        ),
      });
      await CloudFiles(s, index).tidy({'h': path}, () async => true, (_, _) {});
      expect(drive.files.keys, containsAll([folder, other, mine]));
      expect(index.files['h']!.path, contains('~abcdef01'));
      // Its name is free now.
      drive.files.remove(other);
      await CloudFiles(s, index).tidy({'h': path}, () async => true, (_, _) {});
      expect(index.files['h']!.path, path);
      expect(drive.files[mine]!['name'], name);
      expect(drive.files.keys, contains(folder));
    });
  });

  test('move renames into another folder, but not over a file', () async {
    final s = sync();
    await s.prepare();
    await s.write('in/a.json', Uint8List.fromList([1]));
    await s.write('out/b.json', Uint8List.fromList([2]));
    await expectLater(
      s.move('in/a.json', 'out/b.json'),
      throwsA(isA<DriveConflict>()),
    );
    await s.delete('out/b.json');
    await s.move('in/a.json', 'out/b.json');
    expect(await s.stat('in/a.json'), isNull);
    expect((await s.read('out/b.json'))!.bytes, [1]);
    expect(
      drive.files.values.where((f) => f['name'] == 'b.json'),
      hasLength(1),
    );
  });

  test(
    '401 refreshes once and goes on; a second 401 is an auth error',
    () async {
      final s = sync();
      expect(await s.prepare(), isTrue);
      expect(
        drive.requests.where((r) => r.url.host == 'oauth2.example.com'),
        hasLength(1),
      );
      drive.badToken = 'new';
      await expectLater(
        s.listAll(),
        throwsA(
          isA<DriveError>().having(
            (e) => e.problem,
            'problem',
            DriveProblem.auth,
          ),
        ),
      );
    },
  );

  test('5xx is tried again; a full drive is reported', () async {
    drive.badToken = '';
    final s = sync();
    drive.failures.addAll([503, 500]);
    expect(await s.prepare(), isTrue);
    drive.failures.addAll([503, 503, 503, 503]);
    await expectLater(
      s.listAll(),
      throwsA(isA<DriveError>().having((e) => e.status, 'status', 503)),
    );
    drive.failReason = 'storageQuotaExceeded';
    drive.failures.add(403);
    await expectLater(
      s.write('a.json', Uint8List(1)),
      throwsA(
        isA<DriveError>().having(
          (e) => e.problem,
          'problem',
          DriveProblem.full,
        ),
      ),
    );
    drive.failReason = 'rateLimitExceeded';
    drive.failures.addAll([403, 429]);
    await s.write('a.json', Uint8List(1));
    expect(await s.stat('a.json'), isNotNull);
  });
}
