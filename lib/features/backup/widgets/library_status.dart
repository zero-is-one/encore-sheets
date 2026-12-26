import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/models/relative_time.dart';
import '../../../core/theme/encore_colors.dart';
import '../backup_actions.dart';
import '../backup_nav.dart';
import '../pages/place_page.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import 'back_up_now.dart';
import 'backup_hero.dart';
import 'backup_rows.dart';

/// How the whole library stands. One good copy away from this device is
/// enough to count as backed up.
class LibraryStatus extends StatelessWidget {
  const LibraryStatus({required this.nav, required this.onAdd, super.key});

  final BackupNav nav;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final backup = BackupPlaces.shared;
    final places = backup.places;
    final scores = Library.shared.scores.length;
    if (scores == 0) {
      return BackupHero(
        icon: TablerIcons.clock,
        color: EncoreColors.textTertiary,
        title: l10n.cloudBackupEmpty,
        body: l10n.cloudBackupEmptyBody,
      );
    }
    final add = amberButton(l10n.backupAddPlace, onAdd);
    if (places.isEmpty) {
      return BackupHero(
        icon: TablerIcons.alert_circle,
        color: EncoreColors.rose,
        title: l10n.backupNowhere,
        body: l10n.backupNowhereBody(scores),
        actions: [add],
      );
    }
    final states = {for (final p in places) p: BackupPlaces.stateOf(p)};
    BackupPlace? where(bool Function(BackupPlace p, PlaceState s) f) =>
        places.where((p) => f(p, states[p]!)).firstOrNull;

    final fine = [
      for (final p in places)
        if (states[p] == PlaceState.ok) p,
    ];
    final bad = [
      for (final p in places)
        if (states[p] == PlaceState.failing) p,
    ];
    final byHand = [
      for (final p in places)
        if (p.manual) p.id,
    ];
    // Being backed up as the user asked: that it's under way shows here.
    if (where(
          (p, s) =>
              p.id == backup.running &&
              p.manual &&
              p.away &&
              (s == PlaceState.ok || s == PlaceState.manual),
        )
        case final p?) {
      return BackingUpHero(place: p, named: true);
    }
    if (fine.any((p) => p.away)) {
      final names = [for (final p in bad) placeName(l10n, p)];
      return BackupHero(
        icon: TablerIcons.check,
        color: EncoreColors.emerald,
        title: l10n.cloudBackupDone,
        body: bad.isEmpty
            ? l10n.backupAlsoIn(fine.length, relativeTime(l10n, backup.last))
            : '${l10n.backupInSome(fine.length, places.length)} '
                  '${l10n.backupNeedLook(names.length, names.join(', '))}',
        actions: [
          if (places.any((p) => p.away && !p.manual))
            KeepCopyButton(nav: nav)
          else
            BackUpNowButton(nav: nav, ids: byHand),
        ],
      );
    }
    // Nothing away from this device is as it should be. What's on its way
    // there comes before what's wrong.
    if (where((p, s) => p.away && s == PlaceState.first) case final p?) {
      return BackupHero(
        icon: TablerIcons.cloud_upload,
        color: EncoreColors.waiting,
        title: l10n.backupFirstTo(placeName(l10n, p)),
        body: l10n.backupFirstToBody,
      );
    }
    if (where(
          (p, s) => p.away && (s == PlaceState.wifi || s == PlaceState.offline),
        )
        case final p?) {
      final wifi = states[p] == PlaceState.wifi;
      return BackupHero(
        icon: TablerIcons.clock,
        color: EncoreColors.waiting,
        title: wifi ? l10n.backupWaitingWifi : l10n.backupWaiting,
        body: !wifi
            ? l10n.backupWaitingBody(placeName(l10n, p))
            : p.last == null
            ? l10n.backupPlaceWifiBody
            : l10n.backupWaitingWifiBody,
        actions: [if (backup.keepers.isNotEmpty) KeepCopyButton(nav: nav)],
      );
    }
    Widget open(BackupPlace p) => amberButton(
      l10n.backupSeeProblem,
      () => nav.push(placeStep(nav, p.id)),
    );
    if (bad.where((p) => p.away).firstOrNull ?? bad.firstOrNull case final p?) {
      final days = p.daysWithout;
      return BackupHero(
        icon: TablerIcons.alert_circle,
        color: EncoreColors.rose,
        title: days == 0
            ? l10n.cloudBackupFailed
            : l10n.cloudBackupFailedDays(days),
        body: placeProblem(l10n, p),
        actions: [open(p)],
      );
    }
    if (where((p, s) => p.away && s == PlaceState.paused) case final p?) {
      return BackupHero(
        icon: TablerIcons.player_pause,
        color: EncoreColors.waiting,
        title: l10n.cloudBackupPaused,
        body: l10n.cloudBackupPausedBody,
        actions: [
          amberButton(
            l10n.cloudBackupResume,
            () => unawaited(backup.resume(p.id)),
          ),
        ],
      );
    }
    if (where((p, s) => p.away && s == PlaceState.manual) case final p?) {
      return BackupHero(
        icon: TablerIcons.clock,
        color: EncoreColors.textTertiary,
        title: placeLast(l10n, p),
        body: p.problem != null
            ? placeProblem(l10n, p)
            : p.last == null
            ? l10n.backupManuallyNote
            : l10n.backupManualSince,
        actions: [BackUpNowButton(nav: nav, ids: byHand)],
      );
    }
    return BackupHero(
      icon: TablerIcons.device_tablet,
      color: EncoreColors.attention,
      title: l10n.backupOnlyHere,
      body: l10n.backupOnlyHereBody(scores),
      actions: [
        if (byHand.isNotEmpty)
          BackUpNowButton(nav: nav, ids: byHand, soft: true)
        else if (backup.keepers.isNotEmpty)
          KeepCopyButton(nav: nav, soft: true),
        add,
      ],
    );
  }
}

/// "Keep a copy of today", in every place or in the place [id].
class KeepCopyButton extends StatelessWidget {
  const KeepCopyButton({
    required this.nav,
    this.id,
    this.soft = false,
    super.key,
  });

  final BackupNav nav;
  final String? id;

  /// Not the main thing to do here.
  final bool soft;

  /// Keeps the copy, and says how that went.
  Future<void> _keep(AppLocalizations l10n) async {
    final backup = BackupPlaces.shared;
    final ids = id == null ? backup.keepers : [id!];
    final made = await backup.keepCopy(ids: ids);
    nav.toast(
      made == 0
          ? l10n.backupCopyNotKept
          : made < ids.length
          ? l10n.backupCopyKeptSome(made, ids.length)
          : l10n.backupCopyKept,
    );
    unawaited(nav.finder.look());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = BackupPlaces.shared.keeping;
    final label = busy ? l10n.backupKeepingCopy : l10n.backupKeepCopy;
    final onTap = busy ? null : () => unawaited(_keep(l10n));
    return soft ? softButton(label, onTap) : amberButton(label, onTap);
  }
}

/// How far the first backup of a place is.
class FirstBackupProgress extends StatelessWidget {
  const FirstBackupProgress({required this.place, super.key});

  final String place;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final backup = BackupPlaces.shared;
    final done = backup.running == place ? backup.progress : null;
    return BackupProgress(
      value: done,
      text: done == null
          ? l10n.cloudBackupPreparing
          : l10n.backupProgressLine(
              (done * 100).floor(),
              librarySize(l10n, backup.totalBytes),
            ),
    );
  }
}

/// [bytes] as a size, or a symbol while it's still being measured.
String librarySize(AppLocalizations l10n, int? bytes) =>
    bytes == null ? backupSizePending : formatBytes(bytes, l10n.localeName);
