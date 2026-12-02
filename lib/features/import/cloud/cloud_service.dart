import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';

/// A cloud storage service scores can be imported from. Connecting one
/// isn't built yet: the Import menu lists them as coming soon.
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

/// A connected cloud account, shown in the Import menu as a source.
class CloudAccount {
  const CloudAccount({required this.service, required this.name});

  final CloudService service;

  /// The account's name or email, as the service reports it.
  final String name;
}
