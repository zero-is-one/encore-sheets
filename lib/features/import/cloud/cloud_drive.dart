import 'dart:typed_data';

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

/// Browses one cloud account: list a folder, download a file.
abstract class CloudDrive {
  /// The drive for [account], with its secret from [accounts].
  static Future<CloudDrive> open(
    CloudAccount account, {
    CloudAccounts? accounts,
  }) async {
    final secret = await (accounts ?? CloudAccounts.shared).secret(account);
    return switch (account.service) {
      CloudService.webDav => WebDavDrive(
        server: account.server,
        user: account.user,
        password: secret,
      ),
      CloudService.dropbox => DropboxDrive(
        tokens: OAuthTokenStore(accounts ?? CloudAccounts.shared, account),
      ),
      CloudService.oneDrive => OneDriveDrive(
        tokens: OAuthTokenStore(accounts ?? CloudAccounts.shared, account),
      ),
      CloudService.googleDrive => GoogleDrive(
        tokens: OAuthTokenStore(accounts ?? CloudAccounts.shared, account),
      ),
      CloudService.iCloudDrive => throw UnsupportedError('iCloud Drive'),
    };
  }

  /// Checks the account can be reached and read. Throws a [CloudError].
  Future<void> check();

  /// The folders and importable files in [folder] (null: the top),
  /// folders first, each group by name. Throws a [CloudError].
  Future<List<CloudEntry>> list(CloudEntry? folder);

  /// The file's bytes. Throws a [CloudError].
  Future<Uint8List> download(CloudEntry file);
}

/// Why a cloud request failed, for a message the user reads.
enum CloudProblem {
  noServer,
  badAddress,
  badLogin,
  unreachable,
  notFolder,
  status,
}

class CloudError implements Exception {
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
    CloudProblem.status => l10n.cloudErrStatus('${status ?? ''}'),
  };

  @override
  String toString() =>
      'CloudError: ${problem.name}${status == null ? '' : ' ($status)'}';
}

/// The text for anything a cloud request threw.
String cloudErrorText(AppLocalizations l10n, Object e) =>
    e is CloudError ? e.message(l10n) : '$e';
