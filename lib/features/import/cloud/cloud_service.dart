import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/tabler_extra_icons.dart';
import 'google/google_drive_app.dart';
import 'oauth/oauth.dart';

/// A cloud storage service scores can be imported from. Only [available]
/// ones can be connected, and the Import menu lists only those (and
/// [opensFilePicker] ones).
enum CloudService {
  googleDrive,
  dropbox,
  oneDrive,
  iCloudDrive,

  /// A Nextcloud server, signed in to in the browser (Login Flow v2). Its
  /// files are reached over WebDAV, as [webDav]'s are.
  nextcloud,
  webDav;

  String label(AppLocalizations l10n) => switch (this) {
    googleDrive => l10n.cloudServiceGoogleDrive,
    dropbox => l10n.cloudServiceDropbox,
    oneDrive => l10n.cloudServiceOneDrive,
    iCloudDrive => l10n.cloudServiceICloudDrive,
    nextcloud => l10n.cloudServiceNextcloud,
    webDav => l10n.cloudServiceWebDav,
  };

  /// The name in the list of services to connect (WebDAV is "Other WebDAV
  /// server" there, beside Nextcloud).
  String connectLabel(AppLocalizations l10n) =>
      this == webDav ? l10n.importCloudOtherWebDav : label(l10n);

  /// What connecting does, under its name in the list of services.
  String hint(AppLocalizations l10n) => switch (this) {
    googleDrive => l10n.importCloudHintGoogle,
    dropbox || oneDrive => l10n.importCloudHintSignIn,
    iCloudDrive => l10n.importCloudHintICloud,
    nextcloud => l10n.importCloudHintNextcloud,
    webDav => l10n.importCloudHintWebDav,
  };

  /// Whether connecting this service is built (an OAuth service needs its
  /// client id in this build).
  bool get available => switch (this) {
    webDav || nextcloud => true,
    dropbox || oneDrive || googleDrive => oauthConfigFor(this).configured,
    iCloudDrive => false,
  };

  /// Whether it may be reached while the device is [offline]: a server at
  /// home can, on a network without internet, and Windows calls that none.
  bool usable({required bool offline}) =>
      !offline ||
      ((this == webDav || this == nextcloud) &&
          defaultTargetPlatform == TargetPlatform.windows);

  /// Reached through the system file picker instead of a sign-in: iCloud
  /// Drive has no API for other apps, but Apple's picker lists it (iOS,
  /// macOS), and iCloud for Windows keeps a folder of it ([iCloudFolder]).
  bool get opensFilePicker =>
      this == iCloudDrive &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          iCloudFolder != null);

  /// Listed in the system file picker, so the Import menu offers it as a
  /// source that opens the picker: iCloud Drive where [opensFilePicker],
  /// and Google Drive on Android when its app is installed (the
  /// picker opens in Drive). Google Drive can still be connected with
  /// a sign-in as well.
  bool get inFilePicker =>
      opensFilePicker ||
      (this == googleDrive &&
          defaultTargetPlatform == TargetPlatform.android &&
          GoogleDriveApp.installed.value);

  /// Tabler's icon for the service. It has none for iCloud, whose own mark
  /// is a cloud, and WebDAV is any server.
  IconData get icon => switch (this) {
    googleDrive => TablerIcons.brand_google_drive,
    dropbox => TablerExtraIcons.brandDropbox,
    oneDrive => TablerIcons.brand_onedrive,
    iCloudDrive => TablerIcons.cloud,
    nextcloud => TablerIcons.brand_nextcloud,
    webDav => TablerIcons.server,
  };

  /// Tints each connected account's icon so several tell apart.
  Color get tint => switch (this) {
    googleDrive => EncoreColors.emerald,
    dropbox => EncoreColors.sky,
    oneDrive => EncoreColors.sky,
    iCloudDrive => EncoreColors.textPrimary,
    nextcloud => EncoreColors.sky,
    webDav => EncoreColors.textPrimary,
  };

  /// iCloud for Windows' folder (`%USERPROFILE%\iCloudDrive`), or null:
  /// not Windows, or iCloud for Windows isn't set up.
  static String? get iCloudFolder {
    if (debugICloudFolder case final f?) return f.isEmpty ? null : f;
    if (defaultTargetPlatform != TargetPlatform.windows) return null;
    final found = _windowsICloud ??= () {
      final home = Platform.environment['USERPROFILE'] ?? '';
      final dir = '$home\\iCloudDrive';
      return home.isNotEmpty && Directory(dir).existsSync() ? dir : '';
    }();
    return found.isEmpty ? null : found;
  }

  static String? _windowsICloud;

  /// Stands in for [iCloudFolder] in tests ('' : none).
  @visibleForTesting
  static String? debugICloudFolder;
}

/// A connected cloud account, shown in the Import menu as a source. Its
/// password or token is kept in secure storage under [id], never here.
class CloudAccount {
  const CloudAccount({
    required this.service,
    required this.name,
    this.id = '',
    this.server = '',
    this.user = '',
    this.signedOut = false,
  });

  factory CloudAccount.fromJson(Map<String, Object?> j) => CloudAccount(
    id: j['id'] as String? ?? '',
    service:
        CloudService.values.asNameMap()[j['service']] ?? CloudService.webDav,
    name: j['name'] as String? ?? '',
    server: j['server'] as String? ?? '',
    user: j['user'] as String? ?? '',
    signedOut: j['signedOut'] == true,
  );

  /// Tells accounts apart (several can share a service).
  final String id;
  final CloudService service;

  /// The account's name or email, as the service reports it (WebDAV: the
  /// user and server).
  final String name;

  /// The WebDAV address (WebDAV, Nextcloud).
  final String server;

  /// The WebDAV user name (empty: no login).
  final String user;

  /// The service last refused its password or token: it must sign in
  /// again before it can be browsed.
  final bool signedOut;

  CloudAccount copyWith({
    String? name,
    String? server,
    String? user,
    bool? signedOut,
  }) => CloudAccount(
    id: id,
    service: service,
    name: name ?? this.name,
    server: server ?? this.server,
    user: user ?? this.user,
    signedOut: signedOut ?? this.signedOut,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'service': service.name,
    'name': name,
    if (server.isNotEmpty) 'server': server,
    if (user.isNotEmpty) 'user': user,
    if (signedOut) 'signedOut': true,
  };
}
