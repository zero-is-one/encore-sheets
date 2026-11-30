import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/sync/sync_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore_sync_settings');
    await AppStorage.init(dir: tmp);
    SecretStore.reset();
  });

  tearDown(() {
    AppStorage.reset();
    SecretStore.fake = null;
    SecretStore.reset();
    tmp.deleteSync(recursive: true);
  });

  File syncJson() => File('${tmp.path}/library/sync.json');

  test('a plain-text password moves to secure storage', () async {
    final secure = <String, String>{};
    SecretStore.fake = secure;
    syncJson().writeAsStringSync(
      jsonEncode({'server': 'https://dav', 'user': 'me', 'password': 'pw'}),
    );
    final s = SyncSettings.load();
    await s.ready;
    await AppStorage.flush();
    expect(s.password, 'pw');
    expect(secure.values, ['pw']);
    final j = jsonDecode(syncJson().readAsStringSync()) as Map;
    expect(j.containsKey('password'), isFalse);
    expect(j['user'], 'me');

    // Read back from secure storage next time.
    SecretStore.reset();
    final again = SyncSettings.load();
    await again.ready;
    expect(again.password, 'pw');
  });

  test('a new password is never written to sync.json', () async {
    final secure = <String, String>{};
    SecretStore.fake = secure;
    final s = SyncSettings.load();
    await s.ready;
    s.update(() => s.password = 'secret');
    await AppStorage.flush();
    await Future<void>.delayed(Duration.zero);
    expect(secure.values, ['secret']);
    expect(syncJson().readAsStringSync(), isNot(contains('secret')));
  });

  test('without secure storage the old password stays where it was', () async {
    // No fake: the platform store isn't there in tests.
    syncJson().writeAsStringSync(jsonEncode({'password': 'pw'}));
    final s = SyncSettings.load();
    await s.ready;
    await AppStorage.flush();
    expect(s.password, 'pw');
    expect(syncJson().readAsStringSync(), contains('pw'));
  });
}
