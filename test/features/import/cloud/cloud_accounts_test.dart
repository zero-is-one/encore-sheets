import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  late Map<String, String> secrets;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('cloud_accounts');
    await AppStorage.init(dir: tmp);
    secrets = {};
    SecretStore.fake = secrets;
  });

  tearDown(() async {
    AppStorage.reset();
    SecretStore.fake = null;
    await tmp.delete(recursive: true);
  });

  test('keeps accounts, with the password only in secure storage', () async {
    final store = CloudAccounts.load();
    final a = await store.add(
      service: CloudService.webDav,
      name: 'anna@cloud.example.com',
      server: 'https://cloud.example.com/dav/',
      user: 'anna',
      secret: 'hunter2',
    );

    final again = CloudAccounts.load();
    expect(again.all.single.name, 'anna@cloud.example.com');
    expect(again.all.single.server, 'https://cloud.example.com/dav/');
    expect(await again.secret(again.all.single), 'hunter2');
    expect(secrets.values, ['hunter2']);

    await again.remove(a);
    expect(again.all, isEmpty);
    expect(CloudAccounts.load().all, isEmpty);
    expect(secrets, isEmpty);
  });

  test('restored sources and folders go by the account here', () async {
    final store = CloudAccounts.load();
    final here = await store.add(
      service: CloudService.dropbox,
      name: 'Anna',
      secret: 'token',
    );
    AppStorage.write('cloud-accounts', {
      'accounts': [
        {...here.toJson(), 'id': 'old'},
      ],
    });
    AppStorage.write('pdf-sources', {
      'some-score': {'from': 'cloud', 'account': 'old'},
    });
    AppStorage.write('sync_options', {
      'mode': 'cloud',
      'folders': {
        '': {'account': 'old', 'path': 'Music'},
      },
    });
    store.mergeRestored();
    expect(store.all.single.id, here.id);
    final source = AppStorage.read('pdf-sources')!['some-score']! as Map;
    expect(source['account'], here.id);
    final sync = AppStorage.read('sync_options')!;
    expect(sync['mode'], 'cloud');
    expect((sync['folders']! as Map)[''], {
      'account': here.id,
      'path': 'Music',
    });
  });

  test('marks an account signed out, and signs it back in in place', () async {
    final store = CloudAccounts.load();
    final old = await store.add(
      service: CloudService.nextcloud,
      name: 'anna@cloud.example.com',
      server: 'https://cloud.example.com/remote.php/dav/files/anna/',
      user: 'anna',
      secret: 'old-app-password',
    );
    store.setSignedOut(old.id, true);
    await AppStorage.flush();
    expect(CloudAccounts.load().all.single.signedOut, isTrue);

    final fresh = await store.add(
      service: CloudService.nextcloud,
      name: 'Anna (cloud.example.com)',
      server: 'https://cloud.example.com/remote.php/dav/files/anna/',
      user: 'anna',
      secret: 'new-app-password',
    );
    final back = await store.reconnect(store.byId(old.id)!, fresh);

    expect(back.id, old.id);
    expect(back.signedOut, isFalse);
    expect(back.name, 'Anna (cloud.example.com)');
    await AppStorage.flush();
    final again = CloudAccounts.load();
    expect(again.all.map((a) => a.id), [old.id]);
    expect(await again.secret(again.all.single), 'new-app-password');
    expect(secrets.values, ['new-app-password']);
  });
}
