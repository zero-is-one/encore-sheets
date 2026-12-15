import 'dart:io';

import 'package:encore_sheets/features/backup/cloud/icloud_drive.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for ICloudFolder.swift: these tests cover the Dart side only.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> calls;
  late Map<String, ({Uint8List bytes, bool uploaded})> cloud;
  String? fails;

  setUp(() {
    calls = [];
    cloud = {};
    fails = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ICloud.channel, (call) async {
          final args = (call.arguments as Map?) ?? const {};
          final path = args['path'] as String?;
          calls.add(path == null ? call.method : '${call.method} $path');
          if (fails case final code?) throw PlatformException(code: code);
          switch (call.method) {
            case 'list':
              return [
                for (final e in cloud.entries)
                  {
                    'path': e.key,
                    'size': e.value.bytes.length,
                    'modified': 0,
                    'uploaded': e.value.uploaded,
                  },
              ];
            case 'put':
              cloud[path!] = (
                bytes: File(args['from'] as String).readAsBytesSync(),
                uploaded: false,
              );
            case 'waitUploaded':
              cloud[path!] = (bytes: cloud[path]!.bytes, uploaded: true);
            case 'get':
              File(args['to'] as String).writeAsBytesSync(cloud[path]!.bytes);
            case 'delete':
              cloud.remove(path);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ICloud.channel, null);
    ICloud.debugOffered = null;
  });

  final bytes = Uint8List.fromList([1, 2, 3]);

  test('a backup is written only once all its files are in iCloud', () async {
    final drive = ICloudDrive();
    for (var i = 0; i < 10; i++) {
      await drive.write('files/$i', bytes);
      expect(cloud.values.where((f) => !f.uploaded).length, lessThan(9));
    }
    expect(cloud.values.where((f) => !f.uploaded), isNotEmpty);
    await drive.write('backups/a/1.json', bytes);
    expect(cloud.values.every((f) => f.uploaded), isTrue);
    final put = calls.indexOf('put backups/a/1.json');
    for (var i = 0; i < 10; i++) {
      expect(calls.indexOf('waitUploaded files/$i'), lessThan(put));
    }
  });

  test('files a stopped backup left uploading are waited for too', () async {
    cloud['files/old'] = (bytes: bytes, uploaded: false);
    final drive = ICloudDrive();
    expect((await drive.listAll()).single.size, 3);
    await drive.write('backups/a/1.json', bytes);
    expect(
      calls.indexOf('waitUploaded files/old'),
      lessThan(calls.indexOf('put backups/a/1.json')),
    );
  });

  test('reads back what was written; null when there is none', () async {
    final drive = ICloudDrive();
    await drive.write('files/a', bytes);
    expect((await drive.read('files/a'))?.bytes, bytes);
    expect(await drive.read('files/b'), isNull);
  });

  for (final (code, problem) in [
    ('signedOut', DriveProblem.auth),
    ('full', DriveProblem.full),
    ('offline', DriveProblem.unreachable),
    ('failed', DriveProblem.status),
  ]) {
    test('$code is ${problem.name}', () async {
      fails = code;
      await expectLater(
        ICloudDrive().prepare(),
        throwsA(isA<DriveError>().having((e) => e.problem, '', problem)),
      );
    });
  }

  test('is an account only where iCloud is built in', () {
    expect(ICloud.offered, isFalse);
    expect(backupAccount('icloud'), isNull);
    ICloud.debugOffered = true;
    expect(backupAccount('icloud'), same(ICloud.account));
  });
}
