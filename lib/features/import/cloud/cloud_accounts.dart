import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../core/storage/app_storage.dart';
import '../../../core/storage/save_trouble.dart';
import '../../../core/storage/secret_store.dart';
import 'cloud_drive.dart';
import 'cloud_service.dart';
import 'webdav_drive.dart';

/// The connected cloud accounts (`cloud-accounts.json`). Each account's
/// password or token is kept in secure storage, not in that file.
class CloudAccounts extends ChangeNotifier {
  CloudAccounts._() {
    final j = AppStorage.read(_doc) ?? const {};
    final logins = <String, String>{};
    _all = _read(j, logins);
    if (logins.isNotEmpty && !AppStorage.readOnly) {
      unawaited(_keepLogins(logins));
    }
  }

  /// Reads `cloud-accounts.json` afresh (tests; the app uses [shared]).
  @visibleForTesting
  factory CloudAccounts.load() => CloudAccounts._();

  /// Saves passwords found in `cloud-accounts.json` ([_withoutLogin]), by
  /// account id, where they belong, and the file without them.
  Future<void> _keepLogins(Map<String, String> logins) async {
    for (final MapEntry(key: id, value: password) in logins.entries) {
      if (byId(id) case final a? when password.isNotEmpty) {
        await setSecret(a, password);
      }
    }
    _save();
  }

  static List<CloudAccount> _read(
    Map<String, Object?> j, [
    Map<String, String>? logins,
  ]) => [
    for (final a in (j['accounts'] as List?) ?? const [])
      if (a is Map) _withoutLogin(CloudAccount.fromJson(a.cast()), logins),
  ];

  /// [a] without the login typed into its address, which earlier versions
  /// saved with it: the name becomes the account's, and the password goes in
  /// [logins]. An account with a login of its own keeps that.
  static CloudAccount _withoutLogin(
    CloudAccount a,
    Map<String, String>? logins,
  ) {
    if (!a.server.contains('@')) return a;
    try {
      final (:address, :user, :password) = WebDavDrive.split(a.server);
      if (user.isEmpty && password.isEmpty) return a;
      logins?[a.id] = a.user.isEmpty ? password : '';
      return a.copyWith(
        server: address.toString(),
        user: a.user.isEmpty ? user : a.user,
      );
    } on CloudError {
      return a;
    }
  }

  static final shared = CloudAccounts._();

  static const _doc = 'cloud-accounts';

  late List<CloudAccount> _all;

  List<CloudAccount> get all => List.unmodifiable(_all);

  static String _secretKey(CloudAccount a) => 'cloud-${a.id}';

  /// The account's password or token (empty if none).
  Future<String> secret(CloudAccount a) async =>
      await SecretStore.read(_secretKey(a)) ?? '';

  /// Remembers a newly connected account and its [secret].
  Future<CloudAccount> add({
    required CloudService service,
    required String name,
    String server = '',
    String user = '',
    String secret = '',
  }) async {
    final account = CloudAccount(
      id: DateTime.now().microsecondsSinceEpoch.toRadixString(36),
      service: service,
      name: name,
      server: server,
      user: user,
    );
    await SecretStore.write(_secretKey(account), secret);
    _all = [..._all, account];
    _save();
    return account;
  }

  /// Keeps a sign-in to [service] as [name], like [connected].
  Future<CloudAccount> signedIn({
    required CloudService service,
    required String name,
    required String secret,
  }) => connected(service: service, name: name, secret: secret);

  /// Keeps an account the user just connected: the one connected already
  /// with the same login takes [secret] (and is signed in again), so what
  /// refers to it goes on, or a new one is added. The login is the [server]
  /// and [user], or else [name] when that's an email address: any other name
  /// may be somebody else's too.
  Future<CloudAccount> connected({
    required CloudService service,
    required String name,
    required String secret,
    String server = '',
    String user = '',
  }) async {
    for (final a in _all) {
      if (a.service != service || a.server != server || a.user != user) {
        continue;
      }
      if (server.isEmpty && (a.name != name || !name.contains('@'))) continue;
      await setSecret(a, secret);
      setSignedOut(a.id, false);
      return byId(a.id) ?? a;
    }
    return add(
      service: service,
      name: name,
      server: server,
      user: user,
      secret: secret,
    );
  }

  /// Forgets [account] and its secret. Nothing on the service changes.
  Future<void> remove(CloudAccount account) async {
    _all = [
      for (final a in _all)
        if (a.id != account.id) a,
    ];
    _save();
    await SecretStore.write(_secretKey(account), null);
  }

  /// Replaces [account]'s secret (refreshed sign-in tokens).
  Future<void> setSecret(CloudAccount account, String secret) async {
    await SecretStore.write(_secretKey(account), secret);
  }

  /// The account as stored now (null: disconnected).
  CloudAccount? byId(String id) {
    for (final a in _all) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Marks the account with [id] as needing to sign in again (the service
  /// refused its password or token), or clears that.
  void setSignedOut(String id, bool signedOut) {
    final a = byId(id);
    if (a == null || a.signedOut == signedOut) return;
    _replace(a.copyWith(signedOut: signedOut));
  }

  /// Signs [account] back in with [fresh], an account just connected to
  /// the same service: [account] keeps its id (sync folders refer to it)
  /// and takes [fresh]'s login; [fresh] is dropped, unless it was [known]
  /// before. Returns the account; null, with nothing changed, when that's
  /// another connected account's login: two accounts would lead to one folder, and
  /// each place in it would clear the other's backups.
  Future<CloudAccount?> reconnect(
    CloudAccount account,
    CloudAccount fresh, {
    bool known = false,
  }) async {
    if (fresh.id == account.id) return fresh;
    if (known && _otherLogin(account, fresh)) return null;
    await setSecret(account, await secret(fresh));
    if (!known) await SecretStore.write(_secretKey(fresh), null);
    final updated = account.copyWith(
      name: fresh.name,
      server: fresh.server,
      user: fresh.user,
      signedOut: false,
    );
    _all = [
      for (final a in _all)
        if (known || a.id != fresh.id) a.id == account.id ? updated : a,
    ];
    _save();
    return updated;
  }

  /// Whether [a] and [b] may be two logins: a name that's no email address
  /// says nothing.
  static bool _otherLogin(CloudAccount a, CloudAccount b) =>
      a.server != b.server ||
      a.user != b.user ||
      a.server.isEmpty && (!a.name.contains('@') || a.name != b.name);

  /// This device's accounts while a restore is under way, beside the
  /// library folder.
  static File? get _aside {
    final root = AppStorage.root;
    if (root == null) return null;
    return File(
      '${root.parent.path}${Platform.pathSeparator}cloud-accounts-here.json',
    );
  }

  /// Runs [restore], which may replace `cloud-accounts.json`, and then
  /// [mergeRestored]. The accounts are kept in a file of their own
  /// meanwhile: closed part way, the next launch merges them
  /// ([finishRestore]).
  Future<void> through(Future<void> Function() restore) async {
    _dropping++;
    _aside?.writeAsStringSync(jsonEncode(_json()), flush: true);
    try {
      await restore();
    } finally {
      mergeRestored();
      await _dropAside();
    }
  }

  /// At launch: merges the accounts from before a restore the app was
  /// closed in the middle of.
  void finishRestore() {
    final f = _aside;
    if (f == null || !f.existsSync()) return;
    try {
      _all = _read((jsonDecode(f.readAsStringSync()) as Map).cast());
      mergeRestored();
    } on Object catch (e) {
      // Closed before it was written whole: nothing was replaced yet.
      debugPrint('Could not read the accounts from before a restore: $e');
    }
    unawaited(_dropAside());
  }

  /// Raised by each [_dropAside], so an earlier one that still waits stops.
  static int _dropping = 0;

  /// Once they're saved with the others, however long that takes.
  static Future<void> _dropAside() async {
    final f = _aside;
    final turn = ++_dropping;
    await AppStorage.flush();
    final trouble = SaveTrouble.shared;
    if (trouble.unsaved) {
      void look() {
        if (turn == _dropping && trouble.unsaved) return;
        trouble.removeListener(look);
        if (turn == _dropping) _delete(f);
      }

      trouble.addListener(look);
      return;
    }
    if (turn == _dropping) _delete(f);
  }

  static void _delete(File? f) {
    try {
      if (f != null && f.existsSync()) f.deleteSync();
    } on FileSystemException catch (e) {
      debugPrint('Could not delete ${f?.path}: $e');
    }
  }

  /// After a restore replaced `cloud-accounts.json`: this device's
  /// accounts stay, signed in as they were, and the ones only the backup
  /// had are added signed out (backups never hold passwords or tokens).
  /// One signed in here again since has another id: what was restored goes
  /// by the one here.
  void mergeRestored() {
    final j = AppStorage.read(_doc) ?? const {};
    final ids = <String, String>{};
    bool known(CloudAccount a) {
      if (_all.any((b) => b.id == a.id)) return true;
      final same = _all
          .where((b) => b.service == a.service && !_otherLogin(a, b))
          .firstOrNull;
      if (same != null) ids[a.id] = same.id;
      return same != null;
    }

    final restored = _read(j);
    _all = [
      ..._all,
      for (final a in restored)
        if (!known(a)) a.copyWith(signedOut: true),
    ];
    _save();
    if (ids.isEmpty) return;
    // Where PDFs came from, and the sync folders.
    for (final doc in ['pdf-sources', 'sync_options']) {
      if (AppStorage.read(doc) case final j?) {
        AppStorage.write(doc, {
          for (final e in j.entries) e.key: _withAccounts(e.value, ids),
        });
      }
    }
  }

  /// [json] with every `account` in it that [ids] renames renamed.
  static Object? _withAccounts(Object? json, Map<String, String> ids) =>
      switch (json) {
        final Map<Object?, Object?> m => <String, Object?>{
          for (final MapEntry(:key, :value) in m.entries)
            '$key': key == 'account'
                ? ids[value] ?? value
                : _withAccounts(value, ids),
        },
        _ => json,
      };

  void _replace(CloudAccount account) {
    _all = [for (final a in _all) a.id == account.id ? account : a];
    _save();
  }

  void _save() {
    AppStorage.write(_doc, _json());
    notifyListeners();
  }

  Map<String, Object?> _json() => {
    'accounts': [for (final a in _all) a.toJson()],
  };
}
