import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/ensemble/ensemble_peer.dart';
import 'package:encore_sheets/features/ensemble/ensemble_protocol.dart';
import 'package:encore_sheets/features/ensemble/net/ensemble_invite.dart';
import 'package:encore_sheets/features/ensemble/widgets/lead_panel.dart';
import 'package:encore_sheets/features/face/face_gesture.dart';
import 'package:encore_sheets/features/face/face_settings.dart';
import 'package:encore_sheets/features/face/face_turner.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/import/widgets/import_menu_shelf.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/widgets/reader_dialogs.dart';
import 'package:flutter/widgets.dart';

import '../../test/features/backup/places/memory_drive.dart';
import '../../test/features/face/fake_face_source.dart';

// Stand-ins for what a picture needs and a test doesn't have: a camera, other
// players, a cloud account. The screens themselves are the app's own.

/// Before each picture, as the ones before it may have changed these.
Future<void> resetStandIns() async {
  // Drawn by a test, though not in test/.
  // ignore: invalid_use_of_visible_for_testing_member
  ImportMenuShelf.otherApps = OtherApp.values;
  FaceSettings.shared.on = false;
  FaceTurner.shared = FaceTurner();
  BackupPlaces.shared = _places();
  // Drawn by a test, though not in test/.
  // ignore: invalid_use_of_visible_for_testing_member
  SecretStore.fake = {};
  for (final account in [...CloudAccounts.shared.all]) {
    await CloudAccounts.shared.remove(account);
  }
}

/// The Import menu without other apps' names: a store picture shouldn't
/// show other companies' products.
void hideOtherApps() {
  // Drawn by a test, though not in test/.
  // ignore: invalid_use_of_visible_for_testing_member
  ImportMenuShelf.otherApps = const [];
}

/// Face gestures on, with a camera that sees a face.
void useFaceGestures() {
  final settings = FaceSettings.shared..on = true;
  settings.gestures[FaceGesture.turnRight]!.action = ReaderAction.next;
  settings.gestures[FaceGesture.turnLeft]!.action = ReaderAction.previous;
  FaceTurner.shared = _SeeingTurner();
}

class _SeeingTurner extends FaceTurner {
  _SeeingTurner() : super(source: FakeFaceSource.new, supported: true);

  @override
  bool get seesFace => true;

  @override
  bool get centered => true;

  @override
  double strength(FaceGesture g) => g == recognized ? 0.8 : 0;

  void see(FaceGesture gesture) {
    recognized = gesture;
    recognizedCount++;
    notifyListeners();
  }
}

/// The panel names the gesture for three seconds.
Future<void> turnHead() async =>
    (FaceTurner.shared as _SeeingTurner).see(FaceGesture.turnRight);

class _NoLink implements EnsembleLink {
  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

/// Leading three players. Its QR code holds only the code, not this
/// computer's address.
Widget ensembleCard() => Builder(
  builder: (context) {
    const code = 'K7QM';
    final l10n = context.l10n;
    return ReaderDialog(
      eyebrow: l10n.ensembleYouLead,
      title: l10n.ensembleSessionTitle(code),
      width: 480,
      onClose: () {},
      children: [
        const SizedBox(height: 12),
        LeadPanel(
          code: code,
          onEnd: () {},
          onSendCopy: (_) {},
          invite: () async => const EnsembleInvite(code),
          followers: [
            for (final (name, portrait) in [
              ('Maria', false),
              ('Jonas', true),
              ('Aiko', false),
            ])
              EnsemblePeer(_NoLink())
                ..greeted = true
                ..status = PeerStatus(name: name, portrait: portrait, pages: 2),
          ],
        ),
      ],
    );
  },
);

BackupPlaces _places() =>
    BackupPlaces(open: (_) async => MemoryDrive(), metered: () async => false);

/// Backed up to a cloud account and this device a moment ago.
Future<void> backUpToTheCloud() async {
  final accounts = CloudAccounts.shared;
  final account =
      accounts.all.firstOrNull ??
      await accounts.add(
        service: CloudService.googleDrive,
        name: 'maria@example.com',
      );
  final places = BackupPlaces.shared
    ..add((kind: PlaceKind.cloud, ref: account.id));
  for (final p in places.places) {
    places.change(
      p.id,
      (p) => p.last = DateTime.now().subtract(const Duration(minutes: 2)),
    );
    p.changed = false;
  }
  places.answerPrompt();
}
