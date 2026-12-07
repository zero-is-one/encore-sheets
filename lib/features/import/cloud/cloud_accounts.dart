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

  void _save() {
    AppStorage.write(_doc, {
      'accounts': [for (final a in _all) a.toJson()],
    });
    notifyListeners();
  }
}
