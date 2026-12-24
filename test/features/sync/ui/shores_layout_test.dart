import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_event.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:encore_sheets/features/sync/ui/shores_view.dart';
import 'package:encore_sheets/features/sync/ui/sync_prefs.dart';
import 'package:encore_sheets/features/sync/ui/sync_prompter.dart';
import 'package:encore_sheets/features/sync/ui/sync_texts.dart';
import 'package:encore_sheets/l10n/app_localizations.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

SectionValue v(Object? data, [int day = 1]) =>
    SectionValue(at: DateTime.utc(2026, 1, day), data: data);

/// Another device with [count] scores this one lacks, and [changed] (a
/// newer version of one of this device's scores).
class TestPeer extends SyncPeer {
  TestPeer({this.count = 300, this.changed});

  final int count;
  final SideScore? changed;

  @override
  String get id => 'peer';

  @override
  String get name => 'Rehearsal iPad';

  @override
  Future<Snapshot> snapshot(
    SyncLog log,
    SyncProgress progress,
  ) async => Snapshot(
    scores: {
      for (var i = 0; i < count; i++)
        'r$i': SideScore(
          uid: 'r$i',
          title: 'Piece $i',
          sections: {
            ScoreSection.document: v({
              'pages': 1,
              'asset': 'asset:assets/test_scores/x.pdf',
            }),
          },
        ),
      if (changed case final c?) c.uid: c, // ignore: use_null_aware_elements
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

/// A device with one score, marked on its first page.
class MarkedDevice extends LocalSide {
  static SideScore score(double x, int day) => SideScore(
    uid: 'both',
    title: 'Both',
    sections: {
      ScoreSection.annotations: v({
        '0': [
          {
            'k': 'pen',
            'l': 0,
            'p': [x, x],
          },
        ],
      }, day),
    },
  );

  @override
  Future<Snapshot> snapshot({void Function(int, int)? onScore}) async =>
      Snapshot(scores: {'both': score(.1, 5)});
}

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pumpAndSettle();
}

Future<SyncSession> pump(
  WidgetTester tester,
  Size size, {
  SyncOptions options = const SyncOptions(
    direction: SyncDirection.twoWay,
    rule: MergeRule.newest,
  ),
  TestPeer? peer,
  LocalSide? local,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final prefs = SyncPrefs.load()..setOptions(SyncMode.device, options);
  final session = SyncSession(peer ?? TestPeer(), options, local: local);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ShoresView(
            session: session,
            mode: SyncMode.device,
            prefs: prefs,
            otherIcon: TablerIcons.device_tablet,
            prompter: () => DialogPrompter(context, other: 'Rehearsal iPad'),
          ),
        ),
      ),
    ),
  );
  await settle(tester);
  return session;
}

void main() {
  setUp(() => Library.shared = Library.sample());

  for (final size in const [
    Size(834, 1194), // tablet portrait
    Size(1194, 834), // tablet landscape
    Size(390, 844), // phone-width window
    Size(1024, 560), // short desktop window
  ]) {
    testWidgets('lays out at ${size.width.toInt()}×${size.height.toInt()}', (
      tester,
    ) async {
      await pump(tester, size);
      expect(tester.takeException(), isNull);
      expect(find.text('What crosses over'), findsOneWidget);
      // 300 new here; the 16 sample scores, 4 setlists and the library there.
      expect(find.text('Sync 321 changes'), findsOneWidget);
      // The lanes scroll above the bar.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in const [Size(1194, 834), Size(390, 844), Size(1024, 560)]) {
    testWidgets(
      'pages both devices marked are announced at ${size.width.toInt()}',
      (tester) async {
        final s = await pump(
          tester,
          size,
          local: MarkedDevice(),
          peer: TestPeer(count: 0, changed: MarkedDevice.score(.6, 2)),
        );
        expect(s.preview!.keptInk, {'both'});
        expect(
          find.text(
            'Both devices marked 1 score. '
            'The older version goes in a hidden layer.',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('what the warnings and the log say', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(
      l10n.warningText(
        const SyncWarning(
          SyncWarningKind.replacedInk,
          side: SyncSide.there,
          count: 14,
        ),
        'Studio',
      ),
      'This replaces newer markings on 14 scores on Studio.',
    );
    expect(
      l10n.warningText(
        const SyncWarning(
          SyncWarningKind.massDelete,
          side: SyncSide.there,
          count: 12,
          trash: false,
        ),
        'Folder',
      ),
      '12 scores are deleted from Folder. A cloud folder has no Trash.',
    );
    expect(
      l10n.eventText(SyncEvent(SyncEventKind.keptInk, count: 3), ''),
      'Both devices marked 3 scores. The other version is in a hidden layer.',
    );
    expect(
      l10n.eventText(
        SyncEvent(
          SyncEventKind.heldBook,
          name: 'Songbook',
          pieces: 'Waltz',
          side: SyncSide.there,
        ),
        'iPad',
      ),
      contains('only on one side (iPad): Waltz.'),
    );
  });

  testWidgets('a lane lists everything; search and leave some out', (
    tester,
  ) async {
    final s = await pump(tester, const Size(1194, 834));
    await tester.tap(find.text('300'));
    await tester.pumpAndSettle();
    expect(find.text('To this device (300)'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Piece 12');
    await tester.pumpAndSettle();
    expect(find.text('11 shown'), findsOneWidget); // 12, 120–129
    await tester.tap(find.text('Leave all out'));
    await settle(tester);
    expect(s.leftOut, hasLength(11));
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Sync 310 changes'), findsOneWidget);
  });

  testWidgets('"Ask me": answer a whole lane before syncing', (tester) async {
    final mine = Library.shared.scores.first;
    final s = await pump(
      tester,
      const Size(1194, 834),
      options: const SyncOptions(
        direction: SyncDirection.twoWay,
        rule: MergeRule.ask,
      ),
      peer: TestPeer(
        count: 0,
        changed: SideScore(
          uid: mine.uid,
          title: mine.title,
          sections: {
            ScoreSection.details: v({'rating': 5, 'title': mine.title}, 9),
          },
        ),
      ),
    );
    expect(s.pending.where((q) => q.lane == Lane.details), isNotEmpty);
    final semantics = tester.ensureSemantics();
    // The details lane's flow toward this device opens its list.
    await tester.tap(find.bySemanticsLabel(RegExp('Show the scores')).at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use Rehearsal iPad').first);
    await settle(tester);
    expect(s.pending.where((q) => q.lane == Lane.details), isEmpty);
    expect(s.preview!.here.lanes[Lane.details], hasLength(1));
    semantics.dispose();
  });
}
