import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/storage/app_storage.dart';
import '../../core/storage/secret_store.dart';

/// How the library syncs.
enum SyncMethod { nearby, webDav, iCloud }

/// Sync settings and state (`sync.json`): the method, the WebDAV folder,
/// what syncs, and when it last synced. The WebDAV password is kept in
/// secure storage, not in `sync.json`.
class SyncSettings extends ChangeNotifier {
  SyncSettings._() {
    final j = AppStorage.read('sync') ?? const {};
    method = SyncMethod.values.asNameMap()[j['method']] ?? SyncMethod.webDav;
    server = j['server'] as String? ?? '';
    folder = j['folder'] as String? ?? '/Encore Sheets';
    user = j['user'] as String? ?? '';
    scores = j['scores'] as bool? ?? true;
    lastSync = DateTime.tryParse(j['lastSync'] as String? ?? '');
    _legacyPassword = j['password'] as String? ?? '';
    ready = _loadPassword();
  }

  /// Reads `sync.json` afresh (tests; the app uses [shared]).
  @visibleForTesting
  factory SyncSettings.load() => SyncSettings._();

  static final shared = SyncSettings._();

  static const _secretKey = 'webdav-password';

  late SyncMethod method;
  late String server;
  late String folder;
  late String user;

  /// Loaded from secure storage once [ready] completes.
  String password = '';

  /// Completes once the password is loaded.
  late final Future<void> ready;

  /// A plain-text password left in `sync.json` by an older version, kept
  /// there only until secure storage has it.
  String _legacyPassword = '';

  /// Send the score PDFs (off: details, setlists and marks only).
  late bool scores;
  DateTime? lastSync;

  Future<void> _loadPassword() async {
    if (_legacyPassword.isNotEmpty) {
      password = _legacyPassword;
      if (await SecretStore.write(_secretKey, _legacyPassword)) {
        _legacyPassword = '';
        _save();
      }
    } else {
      password = await SecretStore.read(_secretKey) ?? '';
    }
    notifyListeners();
  }

  void update(VoidCallback change) {
    final before = password;
    change();
    if (password != before) {
      _legacyPassword = '';
      unawaited(SecretStore.write(_secretKey, password));
    }
    _save();
    notifyListeners();
  }

  void _save() => AppStorage.write('sync', {
    'method': method.name,
    'server': server,
    'folder': folder,
    'user': user,
    if (_legacyPassword.isNotEmpty) 'password': _legacyPassword,
    'scores': scores,
    'lastSync': lastSync?.toIso8601String(),
  });
}
