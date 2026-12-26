import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/own_route.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../cloud_service.dart';
import '../oauth/oauth.dart';
import '../widgets/cloud_dialog.dart';

/// Waits while the user signs in to OneDrive in the browser, then saves
/// the account and closes with it. Cancel closes with null; a refused or
/// abandoned sign-in closes with null too.
class OneDriveConnectView extends StatefulWidget {
  const OneDriveConnectView({
    required this.signIn,
    required this.save,
    super.key,
  });

  /// Signs in and finds the account's name ('' if it has none).
  final Future<({OAuthTokens tokens, String name})> Function() signIn;

  /// Remembers the signed-in account.
  final Future<CloudAccount> Function(OAuthTokens tokens, String name) save;

  @override
  State<OneDriveConnectView> createState() => _OneDriveConnectViewState();
}

class _OneDriveConnectViewState extends State<OneDriveConnectView> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    if (_failed) setState(() => _failed = false);
    try {
      final (:tokens, :name) = await widget.signIn();
      // Cancelled while the browser was open: keep nothing.
      if (!mounted) return;
      final fallback = context.l10n.cloudServiceOneDrive;
      final account = await widget.save(tokens, name.isEmpty ? fallback : name);
      if (mounted) closeOwnRoute(context, account);
    } on OAuthFailed {
      if (mounted) closeOwnRoute(context);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        CloudDialogTitle(l10n.onedriveConnectTitle),
        if (!_failed)
          Row(
            spacing: 10,
            children: [
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: EncoreColors.amber,
                ),
              ),
              Expanded(
                child: Text(
                  l10n.onedriveWaiting,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textSecondary,
                  ),
                ),
              ),
            ],
          )
        else
          CloudErrorText(l10n.onedriveErrSignIn),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: 8,
          children: [
            SoftButton(
              label: l10n.commonCancel,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 14,
              onTap: () => Navigator.of(context).pop(),
            ),
            if (_failed)
              AmberButton(
                label: l10n.commonRetry,
                icon: TablerIcons.refresh,
                height: 38,
                radius: 10,
                fontSize: 13,
                horizontal: 14,
                onTap: _connect,
              ),
          ],
        ),
      ],
    );
  }
}
