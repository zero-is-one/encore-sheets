import 'dart:io';

import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/features/ensemble/ensemble_card.dart';
import 'package:encore_sheets/features/ensemble/ensemble_peer.dart';
import 'package:encore_sheets/features/ensemble/ensemble_protocol.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/ensemble/shared/shared_scores.dart';
import 'package:encore_sheets/features/ensemble/widgets/lead_panel.dart';
import 'package:encore_sheets/features/ensemble/widgets/shared_notices.dart';
import 'package:encore_sheets/features/ensemble/widgets/start_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import 'shared_helpers.dart';

/// Tablet upright and sideways, and a small desktop window.
const _sizes = [Size(820, 1180), Size(1180, 820), Size(420, 560)];

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(820, 1180),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LocalizedApp(home: Scaffold(body: child)));
  }

  group('before leading', () {
    testWidgets('asks what everyone reads, My version first', (tester) async {
      final prefs = EnsemblePrefs();
      var started = 0;
      for (final size in _sizes) {
        await pump(
          tester,
          SingleChildScrollView(
            child: StartPanel(prefs: prefs, onStart: () => started++),
          ),
          size: size,
        );
        expect(tester.takeException(), isNull, reason: '$size');
      }
      expect(prefs.reads, EnsembleReads.leaders);
      expect((prefs.markings, prefs.keep), (true, false));
      expect(find.text('Off: removed when the session ends'), findsOneWidget);
      await tester.ensureVisible(find.text('Let players keep the scores'));
      await tester.tap(find.text('Let players keep the scores'));
      await tester.ensureVisible(find.text('Include my markings'));
      await tester.tap(find.text('Include my markings'));
      await tester.ensureVisible(find.text('Their own part'));
      await tester.tap(find.text('Their own part'));
      await tester.pump();
      expect(prefs.reads, EnsembleReads.own);
      expect((prefs.markings, prefs.keep), (false, true));
      expect(find.text('COPIES PLAYERS ASK FOR'), findsOneWidget);
      // Chosen last time: chosen already.
      final again = EnsemblePrefs.fromJson(prefs.toJson());
      expect(again.reads, EnsembleReads.own);
      expect((again.markings, again.keep), (false, true));
      await tester.ensureVisible(find.text('Start session'));
      await tester.tap(find.text('Start session'));
      expect(started, 1);
    });

    testWidgets('the Lead door opens it, Back returns', (tester) async {
      await pump(
        tester,
        Stack(
          children: [Positioned.fill(child: EnsembleCard(onClose: () {}))],
        ),
      );
      await tester.tap(find.text('Lead from this score'));
      await tester.pump();
      expect(find.text('What does everyone read?'), findsOneWidget);
      expect(Ensemble.shared.role, EnsembleRole.none);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      expect(find.text('Join someone'), findsOneWidget);
    });
  });

  testWidgets("the leader's list says how far each player is", (tester) async {
    late List<EnsemblePeer> peers;
    await tester.runAsync(() async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      // Closed with its link.
      // ignore: close_sinks
      final s = await Socket.connect('127.0.0.1', server.port);
      final link = EnsembleLink(s, onMessage: (_) {}, onClosed: () {});
      EnsemblePeer peer(
        String name, {
        int ready = 0,
        int total = 12,
        int version = 2,
        bool full = false,
        bool different = false,
        bool connected = true,
      }) => EnsemblePeer(link)
        ..greeted = true
        ..connected = connected
        ..version = version
        ..ready = ready
        ..total = total
        ..full = full
        ..status = PeerStatus(name: name, pages: 9, different: different);
      peers = [
        peer('Anna', ready: 12),
        peer('Ben', ready: 8),
        peer('Chloe', connected: false),
        peer('Dov', full: true, ready: 3),
        peer('Eli', version: 1, total: 0),
        peer('Finn', different: true, ready: 12),
      ];
      link.close();
      await server.close();
    });
    for (final size in _sizes) {
      await pump(
        tester,
        SingleChildScrollView(
          child: LeadPanel(
            code: 'K7QM',
            reads: EnsembleReads.leaders,
            followers: peers,
            invite: () async => const EnsembleInvite('K7QM'),
            onSendCopy: (_) {},
            onEnd: () {},
          ),
        ),
        size: size,
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: '$size');
    }
    for (final said in [
      '6 READING YOUR VERSION',
      'Ready',
      '8 of 12 scores',
      'Reconnecting…',
      'Not enough space',
      'Needs an update',
      'Different version',
    ]) {
      expect(find.text(said), findsOneWidget, reason: said);
    }
  });

  group('when a session ends', () {
    late SharedScores store;
    late Ensemble e;
    const open = Score(id: 7, title: 'Mine');

    Future<SharedSession> ended(
      WidgetTester tester, {
      required bool keep,
      Size size = const Size(820, 1180),
    }) async {
      await tester.runAsync(openLibrary);
      addTearDown(() => tester.runAsync(closeLibrary));
      store = storeOf('player', -1);
      e = Ensemble.separate(store: store);
      final s = store.begin('s1', leader: 'Luke', keep: keep);
      for (final t in ['One', 'Two']) {
        store.add(
          s,
          uid: t,
          key: t,
          hash: t,
          extraHash: t,
          meta: {'title': t},
          ink: const {},
          marks: const {},
        );
      }
      store.end('s1');
      await pump(
        tester,
        Center(
          child: SharedNotices(score: open, session: e),
        ),
        size: size,
      );
      return s;
    }

    testWidgets('keeping allowed: asks, and Remove removes', (tester) async {
      await ended(tester, keep: true, size: _sizes.last);
      expect(tester.takeException(), isNull);
      expect(find.text('Luke ended the session'), findsOneWidget);
      expect(
        find.text('Keep the 2 scores in your library, with your markings?'),
        findsOneWidget,
      );
      expect(find.text('Keep scores'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pump();
      expect(store.sessions, isEmpty);
      expect(find.text('Luke ended the session'), findsNothing);
    });

    testWidgets('keeping off: says they were removed', (tester) async {
      await ended(tester, keep: false);
      expect(find.text('The shared scores were removed.'), findsOneWidget);
      expect(find.text('Keep scores'), findsNothing);
      await tester.tap(find.text('OK'));
      await tester.pump();
      expect(store.sessions, isEmpty);
      expect(find.text('OK'), findsNothing);
    });
  });
}
