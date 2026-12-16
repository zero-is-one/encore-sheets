import 'dart:async';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/links/deep_links.dart';
import 'package:encore_sheets/features/links/encore_link.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('an unknown score says so and stays put', (tester) async {
    final links = StreamController<Uri>();
    addTearDown(links.close);
    final navigator = GlobalKey<NavigatorState>();
    final deepLinks = DeepLinks(navigator, links: links.stream)..start();
    addTearDown(deepLinks.dispose);
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: navigator, home: const Text('home')),
    );

    links.add(Uri.parse('encore://ensemble/ABC123'));
    await tester.pump();
    expect(find.textContaining('library'), findsNothing);

    links.add(Uri.parse('encore://score/9999'));
    await tester.pump();
    await tester.pump();
    expect(find.text('That score isn\'t in this library'), findsOneWidget);
    expect(find.text('home'), findsOneWidget);
    // Let the toast time out.
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the piece already open keeps its reader', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final deepLinks = DeepLinks(navigator, links: const Stream.empty());
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: navigator, home: const Text('reader')),
    );
    final lib = Library.shared;
    final l = lib.activeSetlist!;
    final entry = l.resumeEntry!;
    lib.opened(entry.score.id, recent: false);
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const Text('on top')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('on top'), findsOneWidget);

    final link = SetlistLink(l.uid, piece: entry.score.uid, slot: entry.slot);
    deepLinks.open(link.uri);
    await tester.pumpAndSettle();
    expect(find.text('reader'), findsOneWidget);
    expect(find.text('on top'), findsNothing);
  });
}
