import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:encore_sheets/features/sync/ui/device_parts.dart';
import 'package:encore_sheets/features/sync/ui/lane_sheet.dart';
import 'package:encore_sheets/features/sync/ui/shores_view.dart';
import 'package:encore_sheets/features/sync/ui/sync_prefs.dart';
import 'package:encore_sheets/features/sync/ui/sync_prompter.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// A backup-like peer holding one score that shows a bundled asset.
class _Peer extends SyncPeer {
  @override
  String get id => 'test';

  @override
  String get name => 'Old backup';

  @override
  bool get readOnly => true;

  @override
  bool rereadForRun = false;

  /// Has just what this device has.
  bool same = false;

  @override
  Future<Snapshot> snapshot(SyncLog log, SyncProgress progress) async => same
      ? await LocalSide().snapshot()
      : Snapshot(
          scores: {
            'r': SideScore(
              uid: 'r',
              title: 'Remote piece',
              sections: {
                ScoreSection.document: SectionValue(
                  at: DateTime.utc(2026),
                  data: {'pages': 1, 'asset': 'asset:assets/test_scores/x.pdf'},
                ),
              },
            ),
          },
        );

  @override
  Future<void> fetch(FileRef ref, File dest) async {}

  @override
  Future<void> apply(
    SidePlan plan,
    FileSource local,
    SyncLog log,
    SyncProgress progress,
  ) async {}
}

Future<void> pumpShores(
  WidgetTester tester,
  Size size, {
  SyncPeer? peer,
  SyncOptions? options,
  SyncMode mode = SyncMode.backup,
  VoidCallback? onNothing,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final prefs = SyncPrefs.load();
  if (options != null) prefs.setOptions(mode, options);
  final session = SyncSession(peer ?? _Peer(), const SyncOptions());
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ShoresView(
            session: session,
            mode: mode,
            prefs: prefs,
            otherIcon: TablerIcons.archive,
            onNothing: onNothing,
            prompter: () => DialogPrompter(context, other: 'Old backup'),
          ),
        ),
      ),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => Library.shared = Library.sample());

  for (final size in [const Size(1194, 834), const Size(600, 960)]) {
    testWidgets('the shores lay out at ${size.width}×${size.height}', (
      tester,
    ) async {
      await pumpShores(tester, size);
      expect(find.text('What crosses over'), findsOneWidget);
      expect(find.text('Remote piece'), findsWidgets);
      expect(find.text('New scores'), findsOneWidget);
    });
  }

  for (final finds in [false, true]) {
    testWidgets(
      'with no changes, syncing ${finds ? 'can still find new '
                'files' : 'is off'}',
      (tester) async {
        Library.shared = Library.fromJson({'scores': <Object?>[]});
        await pumpShores(
          tester,
          const Size(1194, 834),
          peer: _Peer()
            ..same = true
            ..rereadForRun = finds,
        );
        expect(find.text('Up to date'), finds ? findsNothing : findsOneWidget);
        if (!finds) return;
        await tester.tap(find.text('Sync'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Sync again'), findsOneWidget);
      },
    );
  }

  testWidgets('with nothing to sync, another device is told so', (
    tester,
  ) async {
    Library.shared = Library.fromJson({'scores': <Object?>[]});
    var done = 0;
    await pumpShores(
      tester,
      const Size(600, 960),
      peer: _Peer()..same = true,
      onNothing: () => done++,
    );
    expect(find.text('Up to date'), findsOneWidget);
    await tester.tap(find.text('Done'));
    expect(done, 1);
  });

  testWidgets('a lane lists its scores, in a short window too', (tester) async {
    await pumpShores(tester, const Size(700, 420));
    final view = tester.widget<ShoresView>(find.byType(ShoresView));
    showLaneSheet(
      tester.element(find.byType(ShoresView)),
      session: view.session,
      lane: Lane.newScores,
      side: SyncSide.here,
    ).ignore();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(LaneSheet),
        matching: find.text('Remote piece'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('segments go onto a second line, whole', (tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Center(
          child: SizedBox(
            width: 260,
            child: Segments<String>(
              values: const ['To Anna’s practice tablet', 'To this device'],
              value: 'To this device',
              label: (s) => s,
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('To this device')).dy,
      greaterThan(tester.getTopLeft(find.textContaining('Anna')).dy),
    );
  });

  testWidgets('switching a lane off and syncing', (tester) async {
    await pumpShores(
      tester,
      const Size(1194, 834),
      mode: SyncMode.device,
      options: const SyncOptions(direction: SyncDirection.toThis),
    );
    // The other side lacks the sample scores: with deleting on they'd go to
    // the Trash. Switch that lane off.
    await tester.tap(find.text('To the Trash'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sync 1 change'), findsOneWidget);

    await tester.tap(find.text('Sync 1 change'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sync again'), findsOneWidget);
    expect(
      Library.shared.scores.where((s) => s.title == 'Remote piece'),
      hasLength(1),
    );
  });
}
