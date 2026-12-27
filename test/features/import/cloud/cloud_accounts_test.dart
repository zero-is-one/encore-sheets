import 'dart:io';

import 'package:encore_sheets/core/library/pdf_sources.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/save_trouble.dart';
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

  test('a login saved in an address moves to where it belongs', () async {
    SecretStore.reset();
    AppStorage.write('cloud-accounts', {
      'accounts': [
        {
          'id': 'nas',
          'service': 'webDav',
          'name': 'nas.example',
          'server': 'https://anna:s3cr%40t@nas.example/dav/',
        },
      ],
    });
    AppStorage.write('pdf-sources', {
      'some-score': {
        'now': {
          'origin': 'cloud',
          'account': 'nas',
          'file': 'https://anna:s3cr%40t@nas.example/dav/A.pdf',
        },
        'same': true,
      },
    });
    final store = CloudAccounts.load();
    PdfSources.shared.load();
    final a = store.all.single;
    expect(a.server, 'https://nas.example/dav/');
    expect(a.user, 'anna');
    expect(await store.secret(a), 's3cr@t');
    expect(
      PdfSources.shared.of('some-score')!.file,
      'https://nas.example/dav/A.pdf',
    );
    await pumpEventQueue();
    await AppStorage.flush();
    for (final doc in ['cloud-accounts', 'pdf-sources']) {
      expect('${AppStorage.read(doc)}', isNot(contains('s3cr')), reason: doc);
    }
  });

  test('restored sources and folders go by the account here', () async {
    final store = CloudAccounts.load();
    final here = await store.add(
      service: CloudService.dropbox,
      name: 'anna@example.com',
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

  test('closed while a restore replaces the file, the accounts here are '
      'merged at the next launch', () async {
    final store = CloudAccounts.load();
    final here = await store.add(
      service: CloudService.dropbox,
      name: 'Anna',
      secret: 'token',
    );
    await AppStorage.flush();
    final aside = File(
      '${AppStorage.root!.parent.path}/cloud-accounts-here.json',
    );
    final old = {
      'accounts': [
        {...here.toJson(), 'id': 'old', 'name': 'Bo'},
      ],
    };
    late String kept;
    await store.through(() async => kept = aside.readAsStringSync());
    expect(aside.existsSync(), isFalse);

    // As it is on the disk when closed just after the swap.
    aside.writeAsStringSync(kept);
    AppStorage.write('cloud-accounts', old);
    final again = CloudAccounts.load()..finishRestore();
    expect(
      [for (final a in again.all) (a.name, a.signedOut)],
      [('Anna', false), ('Bo', true)],
    );
    await AppStorage.flush();
    expect(CloudAccounts.load().all, hasLength(2));
    for (var i = 0; aside.existsSync() && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(aside.existsSync(), isFalse);
  });

  test('the accounts here stay kept while they cannot be saved after a '
      'restore', () async {
    addTearDown(SaveTrouble.shared.reset);
    final store = CloudAccounts.load();
    await store.add(service: CloudService.dropbox, name: 'Anna');
    await AppStorage.flush();
    final aside = File(
      '${AppStorage.root!.parent.path}/cloud-accounts-here.json',
    );
    final saved = AppStorage.file('cloud-accounts.json');
    // Nothing can be written over a folder.
    await store.through(() async {
      saved.deleteSync();
      Directory('${saved.path}/x').createSync(recursive: true);
    });
    expect(SaveTrouble.shared.unsaved, isTrue);
    expect(aside.existsSync(), isTrue);

    Directory(saved.path).deleteSync(recursive: true);
    await AppStorage.flush();
    expect(SaveTrouble.shared.unsaved, isFalse);
    expect(aside.existsSync(), isFalse);
    expect(saved.readAsStringSync(), contains('Anna'));
  });

  test('connecting the same login again keeps the account, whatever refers '
      'to it', () async {
    final store = CloudAccounts.load();
    Future<CloudAccount> dropbox(String name, String secret) async {
      // Ids are made of the time.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return store.connected(
        service: CloudService.dropbox,
        name: name,
        secret: secret,
      );
    }

    final anna = await dropbox('anna@example.com', 'one');
    store.setSignedOut(anna.id, true);
    final again = await dropbox('anna@example.com', 'two');
    expect((again.id, again.signedOut), (anna.id, false));
    expect(await store.secret(anna), 'two');
    // As when it was signed in again from its place.
    expect((await store.reconnect(anna, again))!.id, anna.id);
    expect(await store.secret(anna), 'two');

    // Another one, and names two people may have.
    final bo = await dropbox('bo@example.com', 'three');
    final some = await dropbox('Dropbox', 'four');
    final other = await dropbox('Dropbox', 'five');
    expect({anna.id, bo.id, some.id, other.id}, hasLength(4));

    // Signed in as Bo in Anna's place: hers doesn't become his, whose
    // folder two places would then clear.
    store.setSignedOut(anna.id, true);
    expect(await store.reconnect(anna, bo, known: true), isNull);
    final still = store.byId(anna.id)!;
    expect((still.name, still.signedOut), ('anna@example.com', true));
    expect(await store.secret(anna), 'two');
    // Nor does one whose name doesn't say whose it is.
    expect(await store.reconnect(some, bo, known: true), isNull);
    expect(store.byId(some.id)!.name, 'Dropbox');
    expect(await store.secret(some), 'four');

    Future<CloudAccount> server(String host, String name) => store.connected(
      service: CloudService.nextcloud,
      name: name,
      server: 'https://$host/dav/anna/',
      user: 'anna',
      secret: 'password',
    );
    final home = await server('home', 'anna@home');
    expect((await server('home', 'Anna (home)')).id, home.id);
    expect((await server('work', 'anna@home')).server, contains('work'));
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

    expect(back!.id, old.id);
    expect(back.signedOut, isFalse);
    expect(back.name, 'Anna (cloud.example.com)');
    await AppStorage.flush();
    final again = CloudAccounts.load();
    expect(again.all.map((a) => a.id), [old.id]);
    expect(await again.secret(again.all.single), 'new-app-password');
    expect(secrets.values, ['new-app-password']);
  });

  test('an account that may be another is kept apart, restored or signed '
      'in', () async {
    final store = CloudAccounts.load();
    final home = await store.add(
      service: CloudService.webDav,
      name: 'anna@cloud.example.com',
      server: 'https://cloud.example.com/home/',
      user: 'anna',
    );
    final sources = {
      'some-score': {'from': 'cloud', 'account': 'work'},
    };
    AppStorage.write('cloud-accounts', {
      'accounts': [
        {
          ...home.toJson(),
          'id': 'work',
          'server': 'https://cloud.example.com/work/',
        },
      ],
    });
    AppStorage.write('pdf-sources', sources);
    store.mergeRestored();
    expect([for (final a in store.all) a.id], [home.id, 'work']);
    expect(AppStorage.read('pdf-sources'), sources);

    Future<CloudAccount> google(String name, String secret) async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return store.signedIn(
        service: CloudService.googleDrive,
        name: name,
        secret: secret,
      );
    }

    final one = await google('Google Drive', 'one');
    expect((await google('Google Drive', 'two')).id, isNot(one.id));
    expect(await store.secret(one), 'one');
    final anna = await google('anna@example.com', 'three');
    expect((await google('anna@example.com', 'four')).id, anna.id);
  });
}
