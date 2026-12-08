import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import 'oauth/oauth.dart';

/// A cloud storage service scores can be imported from. Only [available]
/// ones can be connected; the Import menu lists the rest as coming soon.
enum CloudService {
  googleDrive,
  dropbox,
  oneDrive,
  iCloudDrive,
  webDav;

  String label(AppLocalizations l10n) => switch (this) {
    googleDrive => l10n.cloudServiceGoogleDrive,
    dropbox => l10n.cloudServiceDropbox,
    oneDrive => l10n.cloudServiceOneDrive,
    iCloudDrive => l10n.cloudServiceICloudDrive,
    webDav => l10n.cloudServiceWebDav,
  };

  /// Whether connecting this service is built.
  bool get available => switch (this) {
    webDav => true,
    dropbox || oneDrive || googleDrive => oauthConfigFor(this).configured,
    iCloudDrive => false,
  };

  /// A plain icon, not the service's logo.
  IconData get icon => this == webDav ? TablerIcons.server : TablerIcons.cloud;

  /// Tints each connected account's icon so several tell apart.
  Color get tint => switch (this) {
    googleDrive => EncoreColors.emerald,
    dropbox => EncoreColors.sky,
    oneDrive => EncoreColors.sky,
    iCloudDrive => EncoreColors.white(0.85),
    webDav => EncoreColors.amber,
  };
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
  });

  factory CloudAccount.fromJson(Map<String, Object?> j) => CloudAccount(
    id: j['id'] as String? ?? '',
    service:
        CloudService.values.asNameMap()[j['service']] ?? CloudService.webDav,
    name: j['name'] as String? ?? '',
    server: j['server'] as String? ?? '',
    user: j['user'] as String? ?? '',
  );

  /// Tells accounts apart (several can share a service).
  final String id;
  final CloudService service;

  /// The account's name or email, as the service reports it (WebDAV: the
  /// user and server).
  final String name;

  /// The WebDAV server's address.
  final String server;

  /// The WebDAV user name (empty: no login).
  final String user;

  Map<String, Object?> toJson() => {
    'id': id,
    'service': service.name,
    'name': name,
    if (server.isNotEmpty) 'server': server,
    if (user.isNotEmpty) 'user': user,
  };
}
