import 'dart:convert';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/ensemble/mirror_frame.dart';
import 'package:encore_sheets/features/ensemble/mirror_screen.dart';
import 'package:encore_sheets/features/ensemble/remote/remote_screen.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import 'ensemble_helpers.dart';

/// A page the leader drew: one transparent pixel.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> hold(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(key);
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyRepeatEvent(key);
    }
    await tester.sendKeyUpEvent(key);
    await tester.pump();
  }

  testWidgets('the remote sends once per press, Enter too', (tester) async {
    final keys = InputBindings.shared;
    keys.bind(ReaderAction.next, LogicalKeyboardKey.keyB);
    addTearDown(() => keys.unbind(ReaderAction.next, LogicalKeyboardKey.keyB));
    final leader = Ensemble.shared;
    final follower = Ensemble.separate();
    final got = <RemoteCommand>[];
    follower.onCommand = (c, _) => got.add(c);
    await tester.runAsync(() async {
      await leader.lead(asRemote: true);
      expect(await follower.join(leader.code!), EnsembleJoin.joined);
      await until(() => leader.peers.length == 1);
    });
    await tester.pumpWidget(const LocalizedApp(home: RemoteScreen()));
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus;

    final sent = {
      LogicalKeyboardKey.pageDown: RemoteCommand.next,
      LogicalKeyboardKey.arrowLeft: RemoteCommand.previous,
      LogicalKeyboardKey.enter: RemoteCommand.next,
      LogicalKeyboardKey.keyB: RemoteCommand.next,
      LogicalKeyboardKey.arrowDown: RemoteCommand.down,
      LogicalKeyboardKey.arrowUp: RemoteCommand.up,
    };
    for (final key in sent.keys) {
      await hold(tester, key);
    }
    expect(FocusManager.instance.primaryFocus, focused);
    // The last one is there, so are any before it.
    await tester.runAsync(() => until(() => got.contains(RemoteCommand.up)));
    expect(got, sent.values);

    // MIDI pedals too, but not under another route.
    final hub = MidiHub.shared;
    final pedal = (bytes: [0xB0, 20, 127], device: 'Pedal');
    hub.bind(ReaderAction.previous, MidiMessage.fromBytes(pedal.bytes));
    addTearDown(() => hub.bindings[ReaderAction.previous] = []);
    expect(RemoteScreen.showing, isTrue);
    got.clear();
    showDialog<void>(
      context: tester.element(find.byType(RemoteScreen)),
      builder: (_) => const SizedBox(),
    ).ignore();
    await tester.pumpAndSettle();
    hub.receive(pedal);
    await tester.pump(const Duration(seconds: 1));
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    hub.receive(pedal);
    await tester.pump();
    await tester.runAsync(() => until(() => got.isNotEmpty));
    expect(got, [RemoteCommand.previous]);

    await tester.runAsync(() async {
      await follower.leave();
      await leader.leave();
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(RemoteScreen.showing, isFalse);
  });

  testWidgets('Enter turns the mirrored page on', (tester) async {
    final e = Ensemble.shared;
    Library.shared = Library.sample();
    final score = Library.shared.visibleScores.first;
    final moved = <EnsembleState>[];
    e
      ..role = EnsembleRole.follow
      ..spread = true
      ..state = (title: score.title, uid: score.uid, page: 2)
      ..mirror = MirrorFrame(page: 3, png: _png, aspect: 0.7, marks: const [])
      ..onLeaderMoved = moved.add;
    addTearDown(
      () => e
        ..role = EnsembleRole.none
        ..spread = false
        ..spreadPaused = false
        ..mirror = null
        ..state = null
        ..onLeaderMoved = null,
    );
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: nav, home: const SizedBox()),
    );
    MirrorScreen.open(nav.currentContext!).ignore();
    await tester.pumpAndSettle();
    // No leader to tell: it goes on alone, from the mirrored page.
    await hold(tester, LogicalKeyboardKey.enter);
    expect([for (final m in moved) m.page], [4]);
    await tester.pumpAndSettle();
    expect(find.byType(MirrorScreen), findsNothing);
  });
}
