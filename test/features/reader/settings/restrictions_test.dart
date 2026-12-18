import 'dart:async';

import 'package:encore_sheets/core/app_work.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:encore_sheets/features/reader/settings/restrictions.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Restrictions r;
  late DateTime now;

  setUp(() {
    now = DateTime(2026);
    r = Restrictions()
      ..passcode = '1234'
      ..locked.addAll(Restriction.values)
      ..now = () => now;
    addTearDown(r.closeAll);
  });

  void wrong(int times) {
    for (var i = 0; i < times; i++) {
      expect(r.tryCode('0000'), isFalse);
    }
  }

  test('only the opened tool opens', () {
    r.open(LockedTool.annotate);
    for (final t in LockedTool.values) {
      expect(r.locksTool(t), t != LockedTool.annotate, reason: t.name);
    }
    // What happens by itself stays locked.
    expect(r.locks(Restriction.annotations), isTrue);
    r.close(LockedTool.annotate);
    expect(r.locksTool(LockedTool.annotate), isTrue);
  });

  test('five wrong tries: a wait, longer after each wrong one', () {
    wrong(4);
    expect(r.waitLeft, Duration.zero);
    wrong(1);
    expect(r.waitLeft, const Duration(seconds: 30));
    // Not even the right one now.
    expect(r.tryCode('1234'), isFalse);
    for (final next in [1, 2, 5, 5]) {
      now = now.add(r.waitLeft);
      expect(r.waitLeft, Duration.zero);
      wrong(1);
      expect(r.waitLeft, Duration(minutes: next));
    }
    now = now.add(r.waitLeft);
    expect(r.tryCode('1234'), isTrue);
    wrong(4);
    expect(r.waitLeft, Duration.zero);
  });

  test('setting the clock back neither skips nor stretches the wait', () {
    wrong(5);
    now = DateTime(2025);
    expect(r.waitLeft, const Duration(seconds: 30));
    now = now.add(const Duration(seconds: 20));
    expect(r.waitLeft, const Duration(seconds: 10));
  });

  test('the wait is saved, so a restart does not skip it', () {
    final until = DateTime(2026, 1, 1, 12);
    Restrictions.shared
      ..wrongTries = 6
      ..waitUntil = until;
    addTearDown(
      () => Restrictions.shared
        ..wrongTries = 0
        ..waitUntil = null,
    );
    final saved = PrefsStore.toJson()['restrictions']! as Map;
    expect(saved['wrongTries'], 6);
    expect(saved['waitUntil'], until.millisecondsSinceEpoch);
  });

  group('in the background', () {
    void state(WidgetTester tester, List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    const away = [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ];
    const back = [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ];

    testWidgets('everything locks', (tester) async {
      r.open(LockedTool.sync);
      state(tester, [AppLifecycleState.inactive]);
      expect(r.locksTool(LockedTool.sync), isFalse);
      state(tester, away.skip(1).toList());
      expect(r.locksTool(LockedTool.sync), isTrue);
      state(tester, back);
      expect(r.locksTool(LockedTool.sync), isTrue);
    });

    testWidgets("a file picker the tool opened doesn't lock it", (
      tester,
    ) async {
      r.open(LockedTool.import);
      final picker = Completer<void>();
      unawaited(AppWork.during(() => picker.future));
      state(tester, away);
      expect(r.locksTool(LockedTool.import), isFalse);
      // The answer comes just before the app is back.
      picker.complete();
      await tester.pump(const Duration(milliseconds: 100));
      state(tester, back);
      await tester.pump(const Duration(seconds: 5));
      expect(r.locksTool(LockedTool.import), isFalse);
    });

    testWidgets('work that ends while nobody is there locks it', (
      tester,
    ) async {
      r.open(LockedTool.sync);
      final sync = Completer<void>();
      unawaited(AppWork.during(() => sync.future));
      state(tester, away);
      sync.complete();
      await tester.pump(const Duration(seconds: 3));
      expect(r.locksTool(LockedTool.sync), isTrue);
      state(tester, back);
    });
  });
}
