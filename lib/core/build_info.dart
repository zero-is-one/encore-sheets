import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Which build is running: the version from pubspec.yaml (read from the
/// installed app), plus the git commit, branch and build time when built
/// with `tool/dev.ps1` / `tool/dev.sh`, which pass them as dart-defines.
abstract final class BuildInfo {
  static const commit = String.fromEnvironment('GIT_COMMIT');
  static const branch = String.fromEnvironment('GIT_BRANCH');

  /// Local time, `yyyy-MM-dd HH:mm`.
  static const builtAt = String.fromEnvironment('BUILD_TIME');

  static String _version = '';
  static String _buildNumber = '';

  /// Reads the installed version. Call once at startup.
  static Future<void> load() async {
    try {
      final info = await PackageInfo.fromPlatform();
      _version = info.version;
      _buildNumber = info.buildNumber;
    } catch (_) {
      // Tests and unsupported hosts: no version.
    }
  }

  static String get mode => kReleaseMode
      ? 'release'
      : kProfileMode
      ? 'profile'
      : 'debug';

  /// `1.0.0 (1)`; the build number is left out when there is none.
  static String get version {
    if (_version.isEmpty) return '—';
    return _buildNumber.isEmpty || _buildNumber == _version
        ? _version
        : '$_version ($_buildNumber)';
  }

  /// `debug · main@abc1234 · 2026-12-02 14:05`: empty in release builds
  /// with no git details.
  static String get dev => [
    if (!kReleaseMode) mode,
    if (commit.isNotEmpty) branch.isEmpty ? commit : '$branch@$commit',
    if (builtAt.isNotEmpty) builtAt,
  ].join(' · ');

  /// The version, then the dev details if any.
  static String get full => dev.isEmpty ? version : '$version · $dev';
}
