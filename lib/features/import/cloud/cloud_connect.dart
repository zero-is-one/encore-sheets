import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/app_toast.dart';
import 'cloud_accounts.dart';
import 'cloud_service.dart';
import 'dropbox/dropbox_drive.dart';
import 'google/google_drive.dart';
import 'nextcloud/nextcloud_connect_dialog.dart';
import 'onedrive/onedrive_drive.dart';
import 'widgets/webdav_connect_dialog.dart';

/// Connects an account of [service] (a sign-in, or WebDAV's form).
/// Null if cancelled or the service can't be connected in this build.
Future<CloudAccount?> connectCloud(
  BuildContext context,
  CloudService service, {
  CloudAccounts? accounts,
}) async {
  if (!service.available) return null;
  return switch (service) {
    CloudService.webDav => connectWebDav(context, accounts: accounts),
    CloudService.nextcloud => connectNextcloud(context, accounts: accounts),
    CloudService.dropbox => connectDropbox(context, accounts: accounts),
    CloudService.oneDrive => connectOneDrive(context, accounts: accounts),
    CloudService.googleDrive => connectGoogleDrive(context, accounts: accounts),
    CloudService.iCloudDrive => Future.value(),
  };
}

/// Signs a signed-out [account] in again, the same way it was connected.
/// It keeps its id (sync folders refer to it). Null if cancelled, or when
/// the sign-in was another connected account's.
Future<CloudAccount?> reconnectCloud(
  BuildContext context,
  CloudAccount account, {
  CloudAccounts? accounts,
}) async {
  final all = accounts ?? CloudAccounts.shared;
  final before = {for (final a in all.all) a.id};
  final fresh = await connectCloud(context, account.service, accounts: all);
  if (fresh == null) return null;
  final back = await all.reconnect(
    account,
    fresh,
    known: before.contains(fresh.id),
  );
  if (back == null && context.mounted) {
    showAppToast(context, context.l10n.cloudRestoreWhereBody);
  }
  return back;
}
