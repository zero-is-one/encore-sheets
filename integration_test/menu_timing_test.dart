// Frame timings for the reader's toolbar menus, on a real device. Run in
// profile mode (see test_driver/perf_driver.dart for the command); the
// summary is written to build/menu_timing.json and printed.
import 'package:encore_sheets/app.dart';
import 'package:encore_sheets/core/build_info.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/widgets/top_bar_icons.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:encore_sheets/features/reader/widgets/reader_title_block.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

/// The top bar's menu buttons, by icon (icons don't depend on the
/// language or on whether the bar has room for names).
const _menus = {
  'scores': TopBarIcons.scores,
  'setlists': TopBarIcons.setlists,
  'search': TopBarIcons.search,
  'import': TablerIcons.file_import,
  'bookmarks': TopBarIcons.bookmarks,
  'tools': TablerIcons.tool,
};

/// How many times each menu is opened and shut.
const _rounds = 3;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Every frame drawn as on a real device, so the timings are real.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('open and shut each toolbar menu', (tester) async {
    await pdfrxFlutterInitialize();
    await AppStorage.init();
    await BuildInfo.load();
    await Library.load();
    PrefsStore.load();
    ReaderOnboarding.gestureGuideSeen = true;

    await tester.pumpWidget(const EncoreApp());
    await _settle(tester, const Duration(seconds: 3));
    expect(
      find.byType(ReaderTopBar),
      findsOneWidget,
      reason: 'the app should open on a score',
    );

    Finder inBar(IconData icon) => find
        .descendant(of: find.byType(ReaderTopBar), matching: find.byIcon(icon))
        .hitTestable();

    /// Shows the controls if they have hidden themselves.
    Future<void> controls() async {
      if (inBar(TopBarIcons.scores).evaluate().isNotEmpty) return;
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      await tester.tapAt(size.center(Offset.zero));
      await _settle(tester, const Duration(milliseconds: 400));
    }

    Future<void> openAndShut(Finder button) async {
      await controls();
      await tester.tap(button.first);
      await _settle(tester, const Duration(milliseconds: 350));
      // The Tools side menu covers its own button: a tap on the shade
      // beside it shuts it.
      if (button.evaluate().isEmpty) {
        final size = tester.view.physicalSize / tester.view.devicePixelRatio;
        await tester.tapAt(Offset(8, size.height / 2));
      } else {
        await tester.tap(button.first);
      }
      await _settle(tester, const Duration(milliseconds: 250));
    }

    // The very first opens, before anything is built or warm.
    await binding.watchPerformance(() async {
      await controls();
      for (final icon in [TopBarIcons.scores, TopBarIcons.setlists]) {
        await openAndShut(inBar(icon));
      }
    }, reportKey: 'first_opens');

    for (final MapEntry(key: name, value: icon) in _menus.entries) {
      await binding.watchPerformance(() async {
        for (var i = 0; i < _rounds; i++) {
          await openAndShut(inBar(icon));
        }
      }, reportKey: name);
    }

    await binding.watchPerformance(() async {
      for (var i = 0; i < _rounds; i++) {
        await openAndShut(find.byType(ReaderTitleBlock).hitTestable());
      }
    }, reportKey: 'title');

    // Sliding a finger across the four library buttons and back.
    await binding.watchPerformance(() async {
      for (var i = 0; i < _rounds; i++) {
        await controls();
        final stops = [
          for (final icon in [
            TopBarIcons.scores,
            TopBarIcons.setlists,
            TopBarIcons.search,
            TablerIcons.file_import,
          ])
            tester.getCenter(inBar(icon).first),
        ];
        final drag = await tester.startGesture(stops.first);
        for (final at in [...stops, ...stops.reversed]) {
          await drag.moveTo(at);
          await _settle(tester, const Duration(milliseconds: 120));
        }
        await drag.up();
        await tester.tap(inBar(TopBarIcons.scores).first);
        await _settle(tester, const Duration(milliseconds: 250));
      }
    }, reportKey: 'slide');
  });
}

/// Lets real frames run for [time] (animations, a PDF page loading).
Future<void> _settle(WidgetTester tester, Duration time) async {
  final end = DateTime.now().add(time);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}
