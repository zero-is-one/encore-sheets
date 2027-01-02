import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/net/network_status.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_connect.dart';
import '../../import/cloud/cloud_service.dart';
import '../../import/cloud/downloaded_files.dart';
import '../../import/cloud/google/google_drive_app.dart';
import '../../import/cloud/google/google_picker.dart';
import '../../import/cloud/widgets/cloud_accounts_dialog.dart';
import '../../import/cloud/widgets/cloud_browser_dialog.dart';
import '../../import/import_actions.dart';
import '../../import/import_options.dart';
import '../../import/options_ahead.dart';
import '../../import/other_apps/other_app.dart';
import '../../import/other_apps/other_app_actions.dart';
import '../../import/scan/scan_screen.dart';
import '../../import/widgets/import_menu.dart';
import '../../report/problem_messages.dart';
import '../settings/app_prefs.dart';

/// The top bar's Import menu: every way to add scores. A single new score
/// opens in the reader; several are named in a toast. The menu stays up
/// while an import runs (behind the picker, scanner or cloud browser),
/// then closes.
class ImportPopover extends StatelessWidget {
  const ImportPopover({
    required this.onDismiss,
    required this.onOpen,
    super.key,
  });

  final VoidCallback onDismiss;

  /// Opens the only score that came in, on its [details] when asked.
  /// Another file's import may be in front by then.
  final void Function(Score score, {required bool details}) onOpen;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      CloudAccounts.shared,
      NetworkStatus.shared,
      GoogleDriveApp.installed,
    ]),
    builder: (context, _) => _menu(context),
  );

  Widget _menu(BuildContext context) => ImportMenu(
    onSource: (s) => _import(context, s),
    onBlankPaper: () => _imported(context, createFromPaper(context)),
    accounts: CloudAccounts.shared.all,
    offline: NetworkStatus.shared.offline,
    onAccount: (a) => _browse(context, a),
    onConnectCloud: () => _cloudAccounts(context, connecting: true),
    onManageCloud: () => _cloudAccounts(context),
    onReconnect: (a) => _reconnect(context, a),
    onOtherApp: (app) => _otherApp(context, app),
  );

  /// The Cloud accounts window. [connecting] opens it on the first service
  /// with no account yet.
  Future<void> _cloudAccounts(BuildContext context, {bool connecting = false}) {
    final used = {for (final a in CloudAccounts.shared.all) a.service};
    return showCloudAccountsDialog(
      context,
      initial: !connecting
          ? null
          : CloudService.values
                .where((s) => s.available && !used.contains(s))
                .firstOrNull,
      onOpen: (a) => _browse(context, a),
      onReconnect: (a) => _reconnect(context, a),
      onConnect: (s) => _connect(context, s),
      onPickFiles: () => _import(context, ImportSource.iCloud),
      onDisconnect: (a) => _disconnect(context, a),
    );
  }

  /// Imports a library from [app]'s backup, then closes the menu.
  Future<void> _otherApp(BuildContext context, OtherApp app) async {
    if (_locked(context)) return;
    await pickOtherAppBackup(context, app);
    onDismiss();
  }

  /// True (after a toast and closing) when imports are locked. Opening the
  /// menu asked for the passcode, but the app may have been in the
  /// background since.
  bool _locked(BuildContext context) {
    if (!Restrictions.shared.locksTool(LockedTool.import)) return false;
    showAppToast(context, context.l10n.browseImportsLocked);
    onDismiss();
    return true;
  }

  Future<void> _import(BuildContext context, ImportSource source) async {
    if (_locked(context)) return;
    switch (source) {
      case ImportSource.scan:
        final score = await ScanScreen.open(context);
        if (score != null) return onOpen(score, details: false);
      case ImportSource.files:
        if (!context.mounted) return;
        return _imported(context, importFromFiles(context));
      case ImportSource.googleDrive:
        if (!context.mounted) return;
        return _imported(context, importFromGoogleDriveApp(context));
      case ImportSource.iCloud:
        if (!context.mounted) return;
        return _imported(
          context,
          importFromFiles(context, initialDirectory: CloudService.iCloudFolder),
        );
    }
    onDismiss();
  }

  /// Connects an account of [service], then browses it (Google Drive: in
  /// its own picker, which signs in too). Cancelling the sign-in closes
  /// the menu.
  Future<void> _connect(BuildContext context, CloudService service) async {
    if (_locked(context)) return;
    if (service == CloudService.googleDrive) return _pickGoogle(context);
    final account = await connectCloud(context, service);
    if (!context.mounted) return;
    if (account == null) return onDismiss();
    await _browse(context, account);
  }

  /// Signs a signed-out [account] in again, then browses it. Cancelling
  /// the sign-in closes the menu.
  Future<void> _reconnect(BuildContext context, CloudAccount account) async {
    if (_locked(context)) return;
    if (account.service == CloudService.googleDrive) {
      return _pickGoogle(context, account);
    }
    final back = await reconnectCloud(context, account);
    if (!context.mounted) return;
    if (back == null) return onDismiss();
    await _browse(context, back);
  }

  /// Picks files in Google Drive's own picker (of [account], or one it
  /// connects) and imports them. Our own browser would look empty: Google
  /// shows the app only what was picked for it. Cancelling the picker
  /// closes the menu.
  Future<void> _pickGoogle(
    BuildContext context, [
    CloudAccount? account,
  ]) async {
    if (_locked(context)) return;
    return _download(
      context,
      (before) => pickFromGoogle(context, account: account, before: before),
    );
  }

  /// Picks files in [account] and imports them. Cancelling the browser
  /// closes the menu too.
  Future<void> _browse(BuildContext context, CloudAccount account) async {
    if (_locked(context)) return;
    if (account.service == CloudService.googleDrive) {
      return _pickGoogle(context, account);
    }
    return _download(
      context,
      (before) => browseCloud(context, account, before: before),
    );
  }

  /// Imports what [pick] downloads, asking for the Import Settings before
  /// it does. Cancelling closes the menu.
  Future<void> _download(
    BuildContext context,
    Future<List<XFile>?> Function(Future<bool> Function(List<XFile>) before)
    pick,
  ) async {
    final ahead = OptionsAhead();
    try {
      final files = await pick((named) async {
        return context.mounted && await ahead.ask(context, named);
      });
      if (!context.mounted) return;
      if (files == null) return onDismiss();
      await _imported(
        context,
        importFiles(context, files, options: ahead.options),
      );
    } finally {
      await DownloadedFiles.shared.clear();
    }
  }

  Future<void> _disconnect(BuildContext context, CloudAccount account) async {
    final l10n = context.l10n;
    final message = l10n.importCloudDisconnected(account.name);
    final ok = await confirmDestructive(
      context,
      title: l10n.importCloudDisconnectTitle(account.name),
      body: l10n.importCloudDisconnectBody,
      action: l10n.importCloudDisconnect,
    );
    if (!ok) return;
    await CloudAccounts.shared.remove(account);
    if (context.mounted) showAppToast(context, message);
  }

  /// Waits for [imported] scores, then opens the only one (on its details
  /// when asked; not when asked to stay), or names how many were added.
  Future<void> _imported(
    BuildContext context,
    Future<Imported> imported,
  ) async {
    final List<Score> added;
    final AfterImport after;
    try {
      (scores: added, :after) = await imported;
    } on Object catch (e, stack) {
      if (context.mounted) {
        showProblemToast(
          appOverlay(context),
          'importing',
          e,
          stack,
          context.l10n.libraryImportFailed,
        );
      }
      return onDismiss();
    }
    if (!context.mounted) return;
    if (added.length == 1 && after != AfterImport.stay) {
      return onOpen(added.first, details: after == AfterImport.details);
    }
    if (added.isNotEmpty) {
      showScoresAdded(appOverlay(context), context.l10n, added);
    }
    onDismiss();
  }
}
