import 'package:material_ui/material_ui.dart';

import '../../../core/storage/app_storage.dart';
import '../../../core/storage/secret_store.dart';
import 'cloud_service.dart';

/// The connected cloud accounts (`cloud-accounts.json`). Each account's
/// password or token is kept in secure storage, not in that file.
class CloudAccounts extends ChangeNotifier {
  CloudAccounts._() {
    final j = AppStorage.read(_doc) ?? const {};
    _all = [
      for (final a in (j['accounts'] as List?) ?? const [])
        if (a is Map) CloudAccount.fromJson(a.cast()),
    ];
  }

  /// Reads `cloud-accounts.json` afresh (tests; the app uses [shared]).
  @visibleForTesting
  factory CloudAccounts.load() => CloudAccounts._();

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

  /// Keeps a sign-in to [service] as [name]: the account already connected
  /// under that name takes [secret] (and is signed in again), or a new one
  /// is added.
  Future<CloudAccount> signedIn({
    required CloudService service,
    required String name,
    required String secret,
  }) async {
    for (final a in _all) {
      if (a.service != service || a.name != name) continue;
      await setSecret(a, secret);
      setSignedOut(a.id, false);
      return byId(a.id) ?? a;
    }
    return add(service: service, name: name, secret: secret);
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
  /// and takes [fresh]'s login; [fresh] is dropped. Returns the account.
  Future<CloudAccount> reconnect(
    CloudAccount account,
    CloudAccount fresh,
  ) async {
    await setSecret(account, await secret(fresh));
    await SecretStore.write(_secretKey(fresh), null);
    final updated = account.copyWith(
      name: fresh.name,
      server: fresh.server,
      user: fresh.user,
      signedOut: false,
    );
    _all = [
      for (final a in _all)
        if (a.id != fresh.id) a.id == account.id ? updated : a,
    ];
    _save();
    return updated;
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
          .where((b) => b.service == a.service && b.name == a.name)
          .firstOrNull;
      if (same != null) ids[a.id] = same.id;
      return same != null;
    }

    final restored = [
      for (final a in (j['accounts'] as List?) ?? const [])
        if (a is Map) CloudAccount.fromJson(a.cast()),
    ];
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
    AppStorage.write(_doc, {
      'accounts': [for (final a in _all) a.toJson()],
    });
    notifyListeners();
  }
}
