import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_connect.dart';
import '../../import/cloud/cloud_service.dart';
import '../cloud/cloud_peer.dart';
import '../cloud/sync_drive.dart';
import '../cloud/sync_drives.dart';
import '../model/sync_options.dart';
import '../run/sync_session.dart';
import 'device_parts.dart';
import 'folder_chooser.dart';
import 'shores_view.dart';
import 'sync_prefs.dart';
import 'sync_prompter.dart';
import 'sync_texts.dart';

/// Sync with a cloud folder: the folder chosen on this device (or a button
/// to choose one), then the two shores with the folder on the right.
class CloudPanel extends StatefulWidget {
  const CloudPanel({required this.prefs, super.key});

  final SyncPrefs prefs;

  @override
  State<CloudPanel> createState() => _CloudPanelState();
}

class _CloudPanelState extends State<CloudPanel> {
  Future<(SyncSession, SyncDrive)>? _session;
  String _key = '';

  CloudAccount? _account(FolderChoice f) =>
      CloudAccounts.shared.all.where((a) => a.id == f.account).firstOrNull;

  Future<(SyncSession, SyncDrive)> _open(FolderChoice f, CloudAccount a) async {
    final drive = await openSyncDrive(a, path: f.path, id: f.id);
    if (!mounted) throw StateError('closed');
    final peer = CloudPeer(
      drive,
      id: 'cloud-${a.id}-${f.path}',
      name: folderLabel(context.l10n, a, f),
      options: () => SyncRules.effective(
        widget.prefs.options(SyncMode.cloud),
        SyncMode.cloud,
      ),
    );
    final session = SyncSession(peer, widget.prefs.options(SyncMode.cloud));
    session.addListener(() => _noteSignIn(a.id, session));
    return (session, drive);
  }

  /// Cloud accounts says so too when the service refused account [id]'s
  /// sign-in, until it works again.
  static void _noteSignIn(String id, SyncSession s) {
    switch ((s.phase, s.failure)) {
      case (SyncPhase.failed, DriveError(problem: DriveProblem.auth)):
        CloudAccounts.shared.setSignedOut(id, true);
      case (SyncPhase.ready || SyncPhase.done, _):
        CloudAccounts.shared.setSignedOut(id, false);
      default:
        break;
    }
  }

  Future<void> _choose() async {
    final f = await chooseSyncFolder(context);
    // A sync under way keeps its folder, and its place on the screen.
    if (f == null || !mounted || SyncSession.running.value) return;
    widget.prefs.folder = f;
    setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = widget.prefs.folder;
    final a = f == null ? null : _account(f);
    if (f == null || a == null) return _empty(l10n);
    final phone = PhoneScreen.either(context);
    final sideways = PhoneScreen.sideways(context);
    final key = '${a.id}|${f.path}|${f.id}';
    if (key != _key || _session == null) {
      _key = key;
      _session = _open(f, a);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Low, sideways on a phone: while a sync runs, when the folder can't
        // be changed, its log takes this room.
        if (sideways && SyncSession.running.value)
          const SizedBox.shrink()
        else
          Padding(
            padding: phone
                ? EdgeInsets.fromLTRB(16, sideways ? 8 : 12, 16, 0)
                : const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: SyncBox(
              padding: sideways ? 4 : 14,
              child: Row(
                children: [
                  Icon(a.service.icon, color: a.service.tint, size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      folderLabel(l10n, a, f),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: TextSize.subhead,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SoftButton(
                    label: l10n.syncChangeFolder,
                    icon: TablerIcons.folder,
                    height: 44,
                    onTap: SyncSession.running.value
                        ? null
                        : () => unawaited(_choose()),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: FutureBuilder<(SyncSession, SyncDrive)>(
            future: _session,
            builder: (context, snap) {
              // Opening again, it still has what the last one gave.
              final done = snap.connectionState == ConnectionState.done;
              if (snap.error case final e? when done) {
                return _failed(l10n, e, a);
              }
              final s = snap.data;
              if (s == null || !done) {
                return const Center(
                  child: CircularProgressIndicator(color: EncoreColors.amber),
                );
              }
              return ShoresView(
                key: ObjectKey(s.$1),
                session: s.$1,
                mode: SyncMode.cloud,
                prefs: widget.prefs,
                seesAllFiles: s.$2.seesAllFiles,
                otherIcon: TablerIcons.cloud,
                prompter: () => DialogPrompter(context, other: s.$1.peer.name),
                onAgain: () => setState(() => _session = null),
                onSignIn: () => unawaited(_signIn(a)),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Signs [a] in again after its sign-in expired, then tries again.
  Future<void> _signIn(CloudAccount a) async {
    final back = await reconnectCloud(context, a);
    if (back != null && mounted) setState(() => _session = null);
  }

  /// Opening the folder failed: what went wrong, Try again, and for an
  /// expired sign-in, Sign in again for that account.
  Widget _failed(AppLocalizations l10n, Object e, CloudAccount a) {
    final auth = e is DriveError && e.problem == DriveProblem.auth;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.syncError(e),
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.rose,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                SoftButton(
                  label: l10n.commonRetry,
                  icon: TablerIcons.refresh,
                  height: 44,
                  onTap: () => setState(() => _session = null),
                ),
                if (auth)
                  AmberButton(
                    label: l10n.syncSignInAgain,
                    icon: TablerIcons.login,
                    height: 44,
                    onTap: () => unawaited(_signIn(a)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(AppLocalizations l10n) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(PhoneScreen.either(context) ? 16 : 24),
        child: SyncBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.syncCloudTitle,
                style: EncoreText.serif(size: TextSize.headline),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.syncCloudIntro,
                style: EncoreText.sans(
                  size: TextSize.body,
                  color: EncoreColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.syncFolderAdvice,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  color: EncoreColors.textTertiary,
                ),
              ),
              const SizedBox(height: 18),
              AmberButton(
                label: l10n.syncChooseFolder,
                icon: TablerIcons.folder,
                height: 52,
                onTap: () => unawaited(_choose()),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
