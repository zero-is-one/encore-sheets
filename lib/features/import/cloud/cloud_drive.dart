import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import '../../../core/known_problem.dart';
import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../job/import_units.dart';
import 'cloud_accounts.dart';
import 'cloud_service.dart';
import 'dropbox/dropbox_drive.dart';
import 'google/google_drive.dart';
import 'oauth/oauth.dart';
import 'onedrive/onedrive_drive.dart';
import 'webdav_drive.dart';

/// A file or folder in a cloud account.
class CloudEntry {
  const CloudEntry({
    required this.id,
    required this.name,
    this.folder = false,
    this.size,
    this.modified,
  });

  /// Where the service finds it (WebDAV: its full address).
  final String id;
  final String name;
  final bool folder;
  final int? size;
  final DateTime? modified;

  /// A file the importer reads: a PDF, an image, a song sheet or an Encore
  /// package.
  bool get importable =>
      !folder && ImportKind.importable.contains(extensionOf(name));
}

/// A downloaded file as the importer takes it. Cloud names may have slashes
/// in them ("Bach/Busoni.pdf"), which would cut the name short: off the web
/// an [XFile]'s name is the last part of its path.
XFile cloudFile(String name, Uint8List bytes) {
  final plain = name.replaceAll(RegExp(r'[/\\]'), '_');
  return XFile.fromData(bytes, name: plain, path: plain);
}

/// Browses one cloud account: list a folder, download a file.
abstract class CloudDrive {
  /// The drive for [account], with its secret from [accounts]. A refused
  /// login marks the account signed out; a request that works clears it.
  static Future<CloudDrive> open(
    CloudAccount account, {
    CloudAccounts? accounts,
  }) async {
    final all = accounts ?? CloudAccounts.shared;
    return watched(await _open(account, all), all, account.id);
  }

  /// [drive], marking the account [id] in [accounts] signed out when the
  /// service refuses its login, and signed in when a request works.
  @visibleForTesting
  static CloudDrive watched(
    CloudDrive drive,
    CloudAccounts accounts,
    String id,
  ) => _WatchedDrive(drive, accounts, id);

  static Future<CloudDrive> _open(
    CloudAccount account,
    CloudAccounts accounts,
  ) async {
    final secret = await accounts.secret(account);
    return switch (account.service) {
      CloudService.webDav || CloudService.nextcloud => WebDavDrive(
        server: account.server,
        user: account.user,
        password: secret,
      ),
      CloudService.dropbox => DropboxDrive(
        tokens: OAuthTokenStore(accounts, account),
      ),
      CloudService.oneDrive => OneDriveDrive(
        tokens: OAuthTokenStore(accounts, account),
      ),
      CloudService.googleDrive => GoogleDrive(
        tokens: OAuthTokenStore(accounts, account),
      ),
      CloudService.iCloudDrive => throw UnsupportedError('iCloud Drive'),
    };
  }

  /// Checks the account can be reached and read. Throws a [CloudError].
  Future<void> check();

  /// The folders and importable files in [folder] (null: the top),
  /// folders first, each group by name. Throws a [CloudError].
  Future<List<CloudEntry>> list(CloudEntry? folder);

  /// [file] as it is in the account now, null when it's gone. Throws a
  /// [CloudError].
  Future<CloudEntry?> latest(CloudEntry file);

  /// The file's bytes. Throws a [CloudError].
  Future<Uint8List> download(CloudEntry file);
}

/// Marks its account signed out when the service refuses its login, and
/// signed in again when a request works.
class _WatchedDrive implements CloudDrive {
  _WatchedDrive(this._drive, this._accounts, this._id);

  final CloudDrive _drive;
  final CloudAccounts _accounts;
  final String _id;

  Future<T> _watch<T>(Future<T> Function() request) async {
    try {
      final out = await request();
      _accounts.setSignedOut(_id, false);
      return out;
    } on CloudError catch (e) {
      if (e.problem == CloudProblem.badLogin) {
        _accounts.setSignedOut(_id, true);
      }
      rethrow;
    }
  }

  @override
  Future<void> check() => _watch(_drive.check);

  @override
  Future<List<CloudEntry>> list(CloudEntry? folder) =>
      _watch(() => _drive.list(folder));

  @override
  Future<CloudEntry?> latest(CloudEntry file) =>
      _watch(() => _drive.latest(file));

  @override
  Future<Uint8List> download(CloudEntry file) =>
      _watch(() => _drive.download(file));
}

/// Why a cloud request failed, for a message the user reads.
enum CloudProblem {
  noServer,
  badAddress,
  badLogin,
  unreachable,
  notFolder,

  /// The address answers, but not as a Nextcloud server.
  notNextcloud,
  status,
}

class CloudError implements KnownProblem {
  const CloudError(this.problem, {this.status});

  final CloudProblem problem;

  /// The HTTP status the service answered, if any.
  final int? status;

  String message(AppLocalizations l10n) => switch (problem) {
    CloudProblem.noServer => l10n.cloudErrNoServer,
    CloudProblem.badAddress => l10n.cloudErrBadAddress,
    CloudProblem.badLogin => l10n.cloudErrBadLogin,
    CloudProblem.unreachable => l10n.cloudErrUnreachable,
    CloudProblem.notFolder => l10n.cloudErrNotFolder,
    CloudProblem.notNextcloud => l10n.cloudErrNotNextcloud,
    CloudProblem.status => l10n.cloudErrStatus('${status ?? ''}'),
  };

  @override
  String toString() =>
      'CloudError: ${problem.name}${status == null ? '' : ' ($status)'}';
}

/// The text for anything a cloud request threw.
String cloudErrorText(AppLocalizations l10n, Object e) =>
    e is CloudError ? e.message(l10n) : friendlyError(l10n, e);
