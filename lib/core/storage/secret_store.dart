import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Passwords and other secrets, in the platform's secure storage
/// (Keychain, Android Keystore, Windows Credential Manager). When that
/// isn't available (tests, a locked keyring) they're kept in memory for
/// this run only.
abstract final class SecretStore {
  /// On the Mac, the login keychain: the other needs a provisioning
  /// profile, and without one nothing is ever stored.
  static const _storage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );
  static final Map<String, String?> _memory = {};

  /// Stands in for the platform store (tests).
  @visibleForTesting
  static Map<String, String>? fake;

  static Future<String?> read(String key) async {
    if (_memory.containsKey(key)) return _memory[key];
    try {
      final f = fake;
      final v = f != null ? f[key] : await _storage.read(key: key);
      _memory[key] = v;
      return v;
    } on Object catch (e) {
      debugPrint('Secure storage unavailable: $e');
      return null;
    }
  }

  /// Saves [value] (null or empty: deletes it). True if it reached the
  /// secure store, false if it's only kept in memory.
  static Future<bool> write(String key, String? value) async {
    final v = value == null || value.isEmpty ? null : value;
    _memory[key] = v;
    try {
      final f = fake;
      if (f != null) {
        if (v == null) {
          f.remove(key);
        } else {
          f[key] = v;
        }
      } else if (v == null) {
        await _storage.delete(key: key);
      } else {
        await _storage.write(key: key, value: v);
      }
      return true;
    } on Object catch (e) {
      debugPrint('Secure storage unavailable: $e');
      return false;
    }
  }

  /// Forgets what's kept in memory (tests).
  @visibleForTesting
  static void reset() => _memory.clear();
}
