import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_service.dart';
import '../../import/cloud/oauth/oauth.dart';
import 'dropbox_sync_drive.dart';
import 'google_sync_drive.dart';
import 'onedrive_sync_drive.dart';
import 'sync_drive.dart';
import 'webdav_sync_drive.dart';

/// The [SyncDrive] for folder [path] (or [id], for services that address
/// folders by id) of [account].
Future<SyncDrive> openSyncDrive(
  CloudAccount account, {
  required String path,
  String id = '',
  CloudAccounts? accounts,
}) async {
  final all = accounts ?? CloudAccounts.shared;
  final secret = await all.secret(account);
  return switch (account.service) {
    CloudService.webDav || CloudService.nextcloud => WebDavSyncDrive(
      server: account.server,
      folder: path,
      user: account.user,
      password: secret,
    ),
    CloudService.dropbox => DropboxSyncDrive(
      tokens: OAuthTokenStore(all, account),
      folder: path,
    ),
    CloudService.oneDrive => OneDriveSyncDrive(
      tokens: OAuthTokenStore(all, account),
      folder: path,
    ),
    CloudService.googleDrive => GoogleSyncDrive(
      tokens: OAuthTokenStore(all, account),
      folder: path,
      folderId: id,
    ),
    CloudService.iCloudDrive => throw UnsupportedError('iCloud Drive'),
  };
}
