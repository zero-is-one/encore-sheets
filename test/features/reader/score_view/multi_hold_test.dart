import 'package:encore_sheets/features/reader/reader_gestures.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/localized_app.dart';

class _Document extends Fake implements PdfDocument {
  @override
  final List<PdfPage> pages = [_Page(), _Page()];
}

class _Token implements PdfPageRenderCancellationToken {
  @override
  bool isCanceled = false;
  @override
  void cancel() => isCanceled = true;
}

/// A portrait page that never finishes drawing.
class _Page extends Fake implements PdfPage {
  @override
  double get width => 600;
  @override
  double get height => 800;
  @override
  PdfPageRenderCancellationToken createCancellationToken() => _Token();
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #render) return Future<PdfImage?>.value();
    return super.noSuchMethod(invocation);
  }
}

void main() {
  late List<ReaderGesture> ran;
  late ReaderPrefs prefs;

  setUp(() {
    ran = [];
    prefs = ReaderPrefs();
    prefs.gestures[ReaderGesture.twoFingerHold] = ReaderAction.metronome;
    prefs.gestures[ReaderGesture.threeFingerHold] = ReaderAction.nextScore;
  });

  Future<void> pump(WidgetTester tester, {bool performing = false}) =>
      tester.pumpWidget(
        LocalizedApp(
          home: ScoreView(
            document: _Document(),
            page: 0,
            direction: 0,
            twoUp: false,
            scrollMode: false,
            paper: Paper.white,
            prefs: prefs,
            enabled: true,
            performing: performing,
            onGesture: ran.add,
            onTurn: (_) {},
            onPastEnd: (_) {},
            onPageChanged: (_) {},
            onToggleControls: () {},
            onAnnotate: () {},
          ),
        ),
      );

  Future<List<TestGesture>> touch(WidgetTester tester, int fingers) async => [
    for (var i = 0; i < fingers; i++)
      await tester.startGesture(Offset(300 + 60.0 * i, 300), pointer: 10 + i),
  ];

  /// Lifts [fingers], [after] they went down.
  Future<void> lift(
    WidgetTester tester,
    List<TestGesture> fingers, {
    Duration after = const Duration(milliseconds: 600),
  }) async {
    for (final f in fingers) {
      await f.up(timeStamp: after);
    }
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('holds run once, for the number of fingers down', (tester) async {
    await pump(tester);
    for (final (count, gesture) in [
      (1, ReaderGesture.hold),
      (2, ReaderGesture.twoFingerHold),
      (3, ReaderGesture.threeFingerHold),
    ]) {
      ran.clear();
      final fingers = await touch(tester, count);
      await tester.pump(const Duration(milliseconds: 600));
      expect(ran, [gesture]);
      await lift(tester, fingers);
      expect(ran, [gesture]);
    }
  });

  testWidgets('quick touches are taps', (tester) async {
    const quick = Duration(milliseconds: 100);
    await pump(tester);
    await lift(tester, await touch(tester, 2), after: quick);
    await lift(tester, await touch(tester, 3), after: quick);
    expect(ran, [ReaderGesture.twoFingerTap, ReaderGesture.threeFingerTap]);
  });

  testWidgets('a pinch, or a hold set to nothing, runs nothing', (
    tester,
  ) async {
    await pump(tester);
    final pinch = await touch(tester, 2);
    await pinch.last.moveBy(const Offset(60, 0));
    await tester.pump(const Duration(milliseconds: 600));
    await lift(tester, pinch);
    expect(ran, isEmpty);

    prefs.gestures.remove(ReaderGesture.twoFingerHold);
    final fingers = await touch(tester, 2);
    await tester.pump(const Duration(milliseconds: 600));
    await lift(tester, fingers);
    expect(ran, isEmpty);
  });

  testWidgets('locked, a two-finger hold does not run its action', (
    tester,
  ) async {
    await pump(tester, performing: true);
    final fingers = await touch(tester, 2);
    await tester.pump(const Duration(milliseconds: 600));
    await lift(tester, fingers);
    expect(ran, isEmpty);
  });
}
